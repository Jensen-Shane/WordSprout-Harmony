import { util } from '@kit.ArkTS';
import {
  ImportIssue,
  ParseOutcome,
  ParsedBook,
  ParsedEntry,
  ParsedList,
} from '../model/Models';

const MAX_FILE_BYTES: number = 8 * 1024 * 1024;
const MAX_LISTS: number = 200;
const MAX_ENTRIES_PER_LIST: number = 300;
const MAX_TOTAL_ENTRIES: number = 20000;
const MAX_TITLE: number = 60;
const MAX_META: number = 60;
const MAX_UNIT: number = 40;
const MAX_LIST_TITLE: number = 40;
const MAX_NO: number = 8;
const MAX_WORD: number = 80;
const MAX_PHONETIC: number = 60;
const MAX_MEANING: number = 300;

const WORD_RE = new RegExp('^[A-Za-z\\u00C0-\\u024F][A-Za-z\\u00C0-\\u024F\'’\\-/(). ]*$');
const PHONETIC_RE = new RegExp('^/[^/]+/$');
const CJK_RE = new RegExp('[\\u4e00-\\u9fff]');

const TOP_KEYS: string[] = ['format', 'schemaVersion', 'title', 'author', 'source', 'lists'];
const LIST_KEYS: string[] = ['unit', 'title', 'entries'];
const ENTRY_KEYS: string[] = ['no', 'word', 'phonetic', 'meaning', 'derivative', 'parentNo'];

class Collector {
  errors: ImportIssue[] = [];
  warnings: ImportIssue[] = [];

  err(code: string, where: string, message: string): void {
    this.errors.push({ code: code, where: where, message: message });
  }

  warn(code: string, where: string, message: string): void {
    this.warnings.push({ code: code, where: where, message: message });
  }
}

function keysOf(obj: Record<string, Object>): string[] {
  return Object.keys(obj);
}

function hasField(obj: Record<string, Object>, key: string): boolean {
  return keysOf(obj).indexOf(key) >= 0;
}

function fieldOf(obj: Record<string, Object>, key: string): Object | null {
  if (!hasField(obj, key)) {
    return null;
  }
  const v = obj[key];
  if (v === undefined || v === null) {
    return null;
  }
  return v;
}

function asRecord(value: Object | null): Record<string, Object> | null {
  if (value === null || value === undefined) {
    return null;
  }
  if (typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function asArray(value: Object | null): Object[] | null {
  if (value === null || value === undefined) {
    return null;
  }
  if (!Array.isArray(value)) {
    return null;
  }
  return value as Object[];
}

function isStringValue(v: Object | null): boolean {
  return v !== null && typeof v === 'string';
}

function isBoolValue(v: Object | null): boolean {
  return v !== null && typeof v === 'boolean';
}

function isIntegerValue(v: Object | null): boolean {
  if (v === null || typeof v !== 'number') {
    return false;
  }
  const n = v as number;
  return Number.isFinite(n) && Math.floor(n) === n;
}

function checkUnknown(obj: Record<string, Object>, allowed: string[], where: string, c: Collector): void {
  const keys = keysOf(obj);
  for (const key of keys) {
    if (allowed.indexOf(key) < 0) {
      c.warn('W05', where, `未知字段 ${key} 已忽略`);
    }
  }
}

function readString(
  obj: Record<string, Object>,
  key: string,
  maxLen: number,
  required: boolean,
  errorCode: string,
  where: string,
  label: string,
  c: Collector
): string | null {
  if (!hasField(obj, key) || fieldOf(obj, key) === null) {
    if (required) {
      c.err(errorCode, where, `缺少 ${label}`);
    }
    return null;
  }
  const rawObj: Object | null = fieldOf(obj, key);
  if (!isStringValue(rawObj)) {
    c.err(errorCode, where, `${label} 必须是字符串`);
    return null;
  }
  const raw = rawObj as string;
  const value = raw.trim();
  if (value !== raw) {
    c.warn('W04', where, `${label} 首尾有空白，导入时会自动去除`);
  }
  if (value.length === 0) {
    if (required) {
      c.err(errorCode, where, `${label} 不能为空`);
    }
    return '';
  }
  if (value.length > maxLen) {
    c.err(errorCode, where, `${label} 超过 ${maxLen} 字符（当前 ${value.length}）`);
  }
  return value;
}

function decodeUtf8(bytes: Uint8Array): string | null {
  try {
    const decoder = util.TextDecoder.create('utf-8', { fatal: true });
    return decoder.decodeToString(bytes);
  } catch (e) {
    return null;
  }
}

export class WordBookImporter {
  static readonly MAX_FILE_BYTES: number = MAX_FILE_BYTES;

  static parseBytes(bytes: Uint8Array): ParseOutcome {
    if (bytes.length > MAX_FILE_BYTES) {
      return {
        ok: false,
        book: null,
        errors: [{
          code: 'E01',
          where: '文件',
          message: `文件超过 8 MiB（当前 ${bytes.length} 字节）`,
        }],
        warnings: [],
      };
    }
    let offset = 0;
    if (bytes.length >= 3 && bytes[0] === 0xEF && bytes[1] === 0xBB && bytes[2] === 0xBF) {
      offset = 3;
    }
    let text = decodeUtf8(bytes.slice(offset));
    if (text === null) {
      return {
        ok: false,
        book: null,
        errors: [{ code: 'E01', where: '文件', message: '不是合法的 UTF-8 文本' }],
        warnings: [],
      };
    }
    if (text.length > 0 && text.charCodeAt(0) === 0xFEFF) {
      text = text.slice(1);
    }
    let rootObj: Object | null = null;
    try {
      rootObj = JSON.parse(text) as Object | null;
    } catch (e) {
      return {
        ok: false,
        book: null,
        errors: [{ code: 'E01', where: '文件', message: 'JSON 解析失败：格式错误' }],
        warnings: [],
      };
    }
    const root = asRecord(rootObj);
    if (root === null) {
      return {
        ok: false,
        book: null,
        errors: [{ code: 'E01', where: '文件', message: 'JSON 解析失败：顶层必须是对象' }],
        warnings: [],
      };
    }
    return WordBookImporter.validate(root);
  }

  private static validate(root: Record<string, Object>): ParseOutcome {
    const c = new Collector();
    checkUnknown(root, TOP_KEYS, '顶层', c);

    const format = fieldOf(root, 'format');
    if (!isStringValue(format) || (format as string) !== 'wordsprout-book') {
      c.err('E02', '顶层', 'format 必须是 "wordsprout-book"');
    }
    const sv = fieldOf(root, 'schemaVersion');
    if (!isIntegerValue(sv) || (sv as number) !== 1) {
      c.err('E03', '顶层', 'schemaVersion 必须是整数 1，当前只支持该版本');
    }

    const title = readString(root, 'title', MAX_TITLE, true, 'E04', '顶层', 'title', c) ?? '';
    const author = readString(root, 'author', MAX_META, false, 'E05', '顶层', 'author', c);
    const source = readString(root, 'source', MAX_META, false, 'E05', '顶层', 'source', c);

    const listsVal = asArray(fieldOf(root, 'lists'));
    if (listsVal === null || listsVal.length === 0) {
      c.err('E06', '顶层', 'lists 缺失、不是数组或为空');
      return { ok: false, book: null, errors: c.errors, warnings: c.warnings };
    }
    if (listsVal.length > MAX_LISTS) {
      c.err('E06', '顶层', `lists 超过 ${MAX_LISTS} 个（当前 ${listsVal.length}）`);
    }

    const globalWords = new Map<string, number>();
    let total = 0;
    const parsedLists: ParsedList[] = [];

    for (let li = 0; li < listsVal.length; li++) {
      const liNo = li + 1;
      let loc = `第 ${liNo} 个 List`;
      const lstVal = asRecord(listsVal[li]);
      if (lstVal === null) {
        c.err('E07', loc, 'List 必须是对象');
        continue;
      }
      checkUnknown(lstVal, LIST_KEYS, loc, c);

      const unit = readString(lstVal, 'unit', MAX_UNIT, false, 'E07', loc, 'unit', c);
      const listTitle = readString(lstVal, 'title', MAX_LIST_TITLE, true, 'E08', loc, 'title', c);
      if (listTitle !== null && listTitle.length > 0) {
        loc = `第 ${liNo} 个 List（${listTitle}）`;
      }

      const entriesVal = asArray(fieldOf(lstVal, 'entries'));
      if (entriesVal === null || entriesVal.length === 0) {
        c.err('E09', loc, 'entries 缺失、不是数组或为空');
        continue;
      }
      if (entriesVal.length > MAX_ENTRIES_PER_LIST) {
        c.err('E09', loc, `entries 超过 ${MAX_ENTRIES_PER_LIST} 条（当前 ${entriesVal.length}）`);
      }
      total += entriesVal.length;

      const mainNos = new Set<string>();
      const numericNos: number[] = [];
      let allNumeric = true;
      const localWords = new Set<string>();
      const parsedEntries: ParsedEntry[] = [];

      for (let ei = 0; ei < entriesVal.length; ei++) {
        const eloc = `${loc} 第 ${ei + 1} 条`;
        const entVal = asRecord(entriesVal[ei]);
        if (entVal === null) {
          c.err('E10', eloc, '词条必须是对象');
          continue;
        }
        checkUnknown(entVal, ENTRY_KEYS, eloc, c);

        const rawDeriv = fieldOf(entVal, 'derivative');
        let deriv = false;
        if (!isBoolValue(rawDeriv)) {
          c.err('E15', eloc, 'derivative 缺失或不是布尔值');
          deriv = rawDeriv === true;
        } else {
          deriv = rawDeriv as boolean;
        }

        let no: string | null = null;
        if (!hasField(entVal, 'no') || fieldOf(entVal, 'no') === null) {
          c.err('E11', eloc, '缺少 no');
        } else {
          const rawNo = fieldOf(entVal, 'no');
          if (!isStringValue(rawNo)) {
            c.err('E11', eloc, 'no 必须是字符串');
          } else {
            const rawNoStr = rawNo as string;
            const n = rawNoStr.trim();
            if (n !== rawNoStr) {
              c.warn('W04', eloc, 'no 首尾有空白，导入时会自动去除');
            }
            no = n;
            if (n.length === 0) {
              c.err('E11', eloc, 'no 不能为空');
            } else if (n.length > MAX_NO) {
              c.err('E11', eloc, `no 超过 ${MAX_NO} 字符（当前 ${n.length}）`);
            }
            if (deriv) {
              if (n !== '*') {
                c.err('E11', eloc, '派生词的 no 必须为 "*"');
              }
            } else if (n === '*') {
              c.err('E11', eloc, '主词不能使用 no="*"');
            } else if (n.length > 0) {
              if (mainNos.has(n)) {
                c.err('E11', eloc, `主词编号 no=${n} 在本 List 内重复`);
              } else {
                mainNos.add(n);
                let digitsOnly = true;
                for (let i = 0; i < n.length; i++) {
                  const ch = n.charCodeAt(i);
                  if (ch < 48 || ch > 57) {
                    digitsOnly = false;
                    break;
                  }
                }
                if (digitsOnly) {
                  const num = Number(n);
                  if (Number.isFinite(num) && Math.floor(num) === num) {
                    numericNos.push(num);
                  } else {
                    allNumeric = false;
                  }
                } else {
                  allNumeric = false;
                }
              }
            }
          }
        }

        const word = readString(entVal, 'word', MAX_WORD, true, 'E12', eloc, 'word', c);
        let wordValid = false;
        if (word !== null && word.length > 0) {
          if (!WORD_RE.test(word)) {
            c.err('E12', eloc, `word="${word}" 含非法字符（数字/中文/星号等），可能需要清洗 OCR 残留`);
          } else {
            wordValid = true;
          }
          const key = word.toLowerCase();
          if (localWords.has(key)) {
            c.err('E17', eloc, `单词 "${word}" 在本 List 内重复`);
          } else {
            localWords.add(key);
            if (!globalWords.has(key)) {
              globalWords.set(key, liNo);
            } else {
              const firstList = globalWords.get(key) ?? liNo;
              if (firstList !== liNo) {
                c.warn('W01', eloc, `单词 "${word}" 与第 ${firstList} 个 List 重复`);
              }
            }
          }
        }

        let phonetic: string | null = null;
        if (!hasField(entVal, 'phonetic') || fieldOf(entVal, 'phonetic') === null) {
          c.warn('W02', eloc, '缺音标');
        } else {
          const rawPh = fieldOf(entVal, 'phonetic');
          if (!isStringValue(rawPh)) {
            c.err('E13', eloc, 'phonetic 必须是字符串');
          } else {
            const rawPhStr = rawPh as string;
            const ph = rawPhStr.trim();
            if (ph !== rawPhStr) {
              c.warn('W04', eloc, 'phonetic 首尾有空白，导入时会自动去除');
            }
            if (ph.length === 0) {
              c.warn('W02', eloc, '缺音标');
            } else {
              if (ph.length > MAX_PHONETIC) {
                c.err('E13', eloc, `phonetic 超过 ${MAX_PHONETIC} 字符（当前 ${ph.length}）`);
              }
              if (!PHONETIC_RE.test(ph)) {
                c.err('E13', eloc, `phonetic="${ph}" 必须用 /…/ 包裹且中间不再含 /`);
              }
              phonetic = ph;
            }
          }
        }

        const meaning = readString(entVal, 'meaning', MAX_MEANING, true, 'E14', eloc, 'meaning', c);
        if (meaning !== null && meaning.length > 0 && !CJK_RE.test(meaning)) {
          c.warn('W03', eloc, 'meaning 不含中文，请确认是否漏译');
        }

        const parentRaw = fieldOf(entVal, 'parentNo');
        let parentNo: string | null = null;
        if (deriv) {
          if (parentRaw === null) {
            c.err('E16', eloc, '派生词缺少 parentNo');
          } else if (!isStringValue(parentRaw)) {
            c.err('E16', eloc, 'parentNo 必须是字符串');
          } else {
            const rawParentStr = parentRaw as string;
            const p = rawParentStr.trim();
            if (p !== rawParentStr) {
              c.warn('W04', eloc, 'parentNo 首尾有空白，导入时会自动去除');
            }
            if (p.length === 0) {
              c.err('E16', eloc, '派生词的 parentNo 不能为空');
            } else if (!mainNos.has(p)) {
              c.err('E16', eloc, `parentNo="${p}" 未指向本 List 中排在它前面的主词 no`);
            }
            parentNo = p;
          }
        } else if (parentRaw !== null) {
          if (!isStringValue(parentRaw) || (parentRaw as string).trim().length > 0) {
            c.err('E16', eloc, '主词不得填写 parentNo');
          }
        }

        if (wordValid && word !== null && word.length > 0 && meaning !== null && meaning.length > 0 &&
          no !== null && deriv === (no === '*')) {
          parsedEntries.push({
            no: deriv ? '*' : no,
            word: word,
            phonetic: phonetic,
            meaning: meaning,
            derivative: deriv,
            parentNo: deriv ? parentNo : null,
          });
        }
      }

      if (mainNos.size > 0 && numericNos.length > 0 && allNumeric) {
        let sequential = true;
        for (let i = 0; i < numericNos.length; i++) {
          if (numericNos[i] !== i + 1) {
            sequential = false;
            break;
          }
        }
        if (!sequential) {
          c.warn('W06', loc, '主词编号不是从 01 起连续递增，已保留原编号');
        }
      }

      parsedLists.push({
        unit: unit !== null && unit.length > 0 ? unit : null,
        title: listTitle ?? '',
        entries: parsedEntries,
      });
    }

    if (total > MAX_TOTAL_ENTRIES) {
      c.err('E18', '顶层', `全书词条总数超过 ${MAX_TOTAL_ENTRIES}（当前 ${total}）`);
    }

    if (c.errors.length === 0) {
      let entryCount = 0;
      let mainCount = 0;
      for (const list of parsedLists) {
        entryCount += list.entries.length;
        for (const entry of list.entries) {
          if (!entry.derivative) {
            mainCount++;
          }
        }
      }
      const book: ParsedBook = {
        title: title,
        author: author !== null && author.length > 0 ? author : null,
        source: source !== null && source.length > 0 ? source : null,
        lists: parsedLists,
        entryCount: entryCount,
        mainCount: mainCount,
        derivativeCount: entryCount - mainCount,
      };
      return { ok: true, book: book, errors: c.errors, warnings: c.warnings };
    }
    return { ok: false, book: null, errors: c.errors, warnings: c.warnings };
  }
}
