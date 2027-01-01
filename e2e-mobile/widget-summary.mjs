import { readFileSync } from 'node:fs';

const path = process.argv[2];
if (!path) throw new Error('Usage: widget-summary.mjs <widget-results.jsonl>');
const tests = new Map();
const failures = [];
const printed = new Map();
const raw = [];
for (const line of readFileSync(path, 'utf8').split('\n')) {
  if (!line.trim()) continue;
  let event;
  try {
    event = JSON.parse(line);
  } catch {
    raw.push(line);
    continue;
  }
  if (event.type === 'testStart') {
    tests.set(event.test.id, { name: event.test.name });
  } else if (event.type === 'testDone' && !event.hidden) {
    const test = tests.get(event.testID);
    if (test) Object.assign(test, { result: event.result, skipped: event.skipped });
  } else if (event.type === 'error') {
    failures.push(event);
  } else if (event.type === 'print') {
    const messages = printed.get(event.testID) ?? [];
    messages.push(event.message ?? '');
    printed.set(event.testID, messages);
  }
}
const visible = [...tests.values()].filter(test => test.result);
const passed = visible.filter(test => test.result === 'success' && !test.skipped).length;
const skipped = visible.filter(test => test.skipped).length;
const failed = visible.filter(test => ['failure', 'error'].includes(test.result)).length;
console.log(`Flutter widget/unit tests: ${passed} passed, ${failed} failed, ${skipped} skipped.`);
for (const failure of failures) {
  console.error('\n--- ' + (tests.get(failure.testID)?.name ?? 'Flutter test startup') + ' ---');
  const messages = (printed.get(failure.testID) ?? []).filter(message =>
    message !== 'Statistic saved successfully.');
  if (messages.length) console.error(messages.slice(-12).join('\n'));
  console.error(failure.error ?? 'Unknown test error');
  if (failure.stackTrace) console.error(failure.stackTrace.split('\n').slice(0, 12).join('\n'));
}
if (raw.length && (failures.length || failed || visible.length === 0)) console.error(raw.slice(-30).join('\n'));
