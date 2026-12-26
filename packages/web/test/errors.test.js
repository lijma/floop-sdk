import {test} from "node:test";
import assert from "node:assert/strict";
import {installErrorCollection} from "../src/index.js";

test("opt in, sanitize both event types, throttle, and restore", async t => {
  const target = new EventTarget();
  let enabled = false;
  let now = 0;
  t.mock.method(Date, "now", () => now);
  const items = [];
  const client = {submitFeedback: async item => items.push(item)};
  const tracker = installErrorCollection(client,{target, allowed:()=>enabled,
    safeCanvas:()=>({width:1,height:1,toDataURL:()=>"data:image/png;base64,aGk="})});
  await tracker.record(null);
  enabled = true;
  const error = {name:"TypeError",stack:"private\n at a (https://private/path/main.js:5:9)\n at private"};
  target.dispatchEvent(Object.assign(new Event("error"),{error}));
  await tracker.record(null);
  assert.deepEqual(items[0].context.floopError,{platform:"web",source:"error",type:"TypeError",frames:["main.js:5:9"]});
  assert.equal(items[0].attachments[0].id,"screenshot");
  assert.ok(!JSON.stringify(items).includes("private"));
  await tracker.record(error);
  assert.equal(items.length,1);
  target.dispatchEvent(new Event("unhandledrejection"));
  await Promise.resolve();
  assert.equal(items[1].context.floopError.source,"rejection");
  for(const name of ["SyntaxError","NetworkError","RangeError","TimeoutError"]) await tracker.record({name});
  assert.equal(items.length,5);
  now = 60001;
  await tracker.record(error);
  assert.equal(items.length,6);
  tracker.uninstall();
  await tracker.record(null);
  assert.equal(items.length,6);
});

test("omit unsafe screenshots and contain submission failures", async () => {
  const target = new EventTarget();
  const items = [];
  const client = {submitFeedback: async item => {items.push(item); throw Error("offline");}};
  for (const safeCanvas of [undefined,()=>{throw Error("tainted");},
    ()=>({width:3000,height:3000}),()=>({width:1,height:1,toDataURL:()=>"data:,"})]) {
    const tracker = installErrorCollection(client,{target,allowed:()=>true,safeCanvas});
    await tracker.record(null);
    tracker.uninstall();
  }
  assert.equal(items.length,4);
  assert.ok(items.every(item=>item.attachments.length===0));
  let count=0;
  const tracker = installErrorCollection(client,{target,allowed:()=>++count===1});
  await tracker.record(null);
  assert.equal(items.length,4);
  tracker.uninstall();
});

test("uses the browser event target by default", () => {
  globalThis.window = new EventTarget();
  try {
    installErrorCollection({}, {allowed: Boolean}).uninstall();
  } finally {
    delete globalThis.window;
  }
});
