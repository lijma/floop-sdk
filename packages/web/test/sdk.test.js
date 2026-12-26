import { test, afterEach } from "node:test";
import assert from "node:assert/strict";
import { createFeedbackClient, describeElement, selectElement, selectRegion } from "../src/index.js";

const originals = Object.fromEntries(["fetch","document","window","CSS"].map(key => [key, globalThis[key]]));
afterEach(() => Object.assign(globalThis, originals));

test("submit includes version-scoped credential, identifier and feedback", async () => {
  globalThis.fetch = async (url, options) => {
    assert.equal(url.href, "https://floop.test/api/v1/feedback/p/v");
    assert.equal(options.headers.Authorization, "Bearer key");
    const payload = JSON.parse(options.body);
    assert.equal(payload.body, "hello");
    assert.match(payload.feedbackId, /^[0-9a-f-]{36}$/);
    return {ok:true,json:async () => ({feedbackId:payload.feedbackId})};
  };
  const client = createFeedbackClient({serverUrl:"https://floop.test",projectId:"p",versionId:"v",feedbackKey:"key"});
  assert.ok((await client.submitFeedback({body:"hello"})).feedbackId);
  globalThis.fetch = async () => ({ok:false,status:401});
  await assert.rejects(client.submitFeedback({feedbackId:"id",body:"x",context:{},selection:{},attachments:[]}), /401/);
});

function setupElements() {
  globalThis.CSS = {escape: value => value};
  globalThis.window = {innerWidth:100,innerHeight:100,location:{origin:"https://example.test",pathname:"/app"}};
  const parent = {id:"root", localName:"div"};
  const first = {localName:"button",parentElement:parent};
  const second = {localName:"button",parentElement:parent,getBoundingClientRect:()=>({x:1,y:2,width:3,height:4})};
  parent.children = [first,second];
  return {parent,second};
}
test("describes repeated DOM elements and root", () => {
  const {second} = setupElements();
  assert.equal(describeElement(second).selector,"#root > button:nth-of-type(2)");
  second.parentElement = null;
  assert.equal(describeElement(second).selector,"button");
});
test("selection lifecycle and host callbacks", () => {
  const {second} = setupElements();
  const handlers = new Map();
  globalThis.document = {
    addEventListener: (type, handler) => handlers.set(type, handler),
    removeEventListener: type => handlers.delete(type),
  };
  let selected; let hovered; let cancelled = 0;
  let cancel = selectElement(value => selected=value,{onHover:value=>hovered=value,onCancel:()=>cancelled++});
  handlers.get("pointermove")({target:second});
  assert.equal(hovered.selector,"#root > button:nth-of-type(2)");
  handlers.get("keydown")({key:"x"});
  assert.equal(handlers.size,3);
  handlers.get("click")({target:second,preventDefault(){},stopImmediatePropagation(){}});
  assert.equal(selected.selector,"#root > button:nth-of-type(2)");
  assert.equal(handlers.size,0);
  selectElement(()=>{},{onCancel:()=>cancelled++});
  handlers.get("keydown")({key:"Escape"});
  assert.equal(cancelled,1);
  cancel = selectElement(()=>{});
  handlers.get("pointermove")({target:second});
  cancel();
  assert.equal(handlers.size,0);
});

test("region capture supports drag, hover and cancellation", () => {
  setupElements();
  const handlers = new Map();
  globalThis.document = {
    addEventListener: (type, handler) => handlers.set(type,handler),
    removeEventListener: type => handlers.delete(type),
  };
  const pointer = (clientX,clientY) => ({clientX,clientY,preventDefault(){},stopImmediatePropagation(){}});
  let result; let hover; let cancelled = 0;
  selectRegion(value=>result=value,{onHover:value=>hover=value,onCancel:()=>cancelled++});
  handlers.get("pointermove")(pointer(0,0));
  handlers.get("pointerup")(pointer(0,0));
  handlers.get("keydown")({key:"x"});
  handlers.get("pointerdown")(pointer(8,10));
  handlers.get("pointermove")(pointer(2,7));
  handlers.get("pointerup")(pointer(2,7));
  assert.deepEqual(result.rect,{x:2,y:7,width:6,height:3});
  assert.deepEqual(hover,result.rect);
  assert.equal(handlers.size,0);
  selectRegion(()=>{},{onCancel:()=>cancelled++});
  handlers.get("keydown")({key:"Escape"});
  assert.equal(cancelled,1);
  const cancel = selectRegion(()=>{});
  handlers.get("pointerdown")(pointer(1,1));
  handlers.get("pointermove")(pointer(2,2));
  cancel();
  assert.equal(handlers.size,0);
});

test("canonical submission supports legacy selection and error clients", async () => {
  const client = createFeedbackClient({serverUrl:"https://floop.test",projectId:"p",versionId:"v",feedbackKey:"key"});
  const sent = [];
  globalThis.fetch = async (_, options) => {
    sent.push(JSON.parse(options.body));
    return {ok:true,json:async () => ({feedbackId:"id"})};
  };
  const selection = {element:"button"};
  const exception = {platform:"web",source:"caught",type:"RangeError",frames:[]};
  await client.submitFeedback({body:"button",feedbackId:"id",selection});
  await client.submitFeedback({body:"test",exception});
  await client.submitFeedback({body:"test",context:{floopError:exception}});
  assert.equal(sent[0].id,"sdk:id");
  assert.equal(sent[0].type,"feedback");
  assert.deepEqual(sent[0].anchor,selection);
  assert.equal(sent[0].exception,null);
  for (const data of sent.slice(1)) {
    assert.equal(data.type,"error");
    assert.deepEqual(data.exception,exception);
    assert.deepEqual(data.context.floopError,exception);
    assert.equal(data.anchor,null);
  }
});
