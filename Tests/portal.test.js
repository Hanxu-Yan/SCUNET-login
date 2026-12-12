const assert = require("node:assert/strict");
const {readFileSync} = require("node:fs");
const {runInNewContext} = require("node:vm");
const {join} = require("node:path");
const script = readFileSync(join(__dirname, "../Resources/portal.js"), "utf8");

class Input {
  constructor(type) { this.type = type; this.value = ""; }
  getClientRects() { return [1]; }
  dispatchEvent() {}
}
function form() {
  const fields = {username: new Input("text"), pwd: new Input("password")};
  let clicks = 0;
  fields.loginLink = {getClientRects: () => [1], click: () => { clicks++; }};
  const page = {
    URL, Event, HTMLInputElement: Input, location: {href: "http://192.168.2.135/eportal/index.jsp"},
    document: {getElementById: id => fields[id], querySelectorAll: () => []},
    getComputedStyle: () => ({visibility: "visible"}), window: {},
    savedAccount: "", savedPassword: "", replaceExisting: false, canSubmit: true
  };
  return {fields, page, run: () => runInNewContext(script, page), clicks: () => clicks};
}
const saved = {savedAccount: "sample", savedPassword: "sample!'\\秘密"};
const fresh = form();
assert.equal(fresh.run(), "empty");
Object.assign(fresh.page, saved);
assert.equal(fresh.run(), "submitted");
assert.equal(fresh.fields.pwd.value, saved.savedPassword);
assert.equal(fresh.run(), "manual");
assert.equal(fresh.clicks(), 1);

for (const href of ["http://example.invalid/eportal/index.jsp", "http://192.168.2.135/eportal/other.jsp"]) {
  const other = form();
  other.page.location.href = href;
  Object.assign(other.page, saved);
  other.run();
  assert.equal(other.fields.pwd.value, "");
  assert.equal(other.clicks(), 0);
}
const partial = form();
partial.fields.pwd.value = "stale";
Object.assign(partial.page, saved);
assert.equal(partial.run(), "submitted");
assert.equal(partial.fields.pwd.value, saved.savedPassword);
const mismatch = form();
mismatch.fields.username.value = "another user";
Object.assign(mismatch.page, saved);
assert.equal(mismatch.run(), "differentAccount");
assert.equal(mismatch.fields.pwd.value, "");
mismatch.page.replaceExisting = true;
assert.equal(mismatch.run(), "submitted");
assert.equal(mismatch.fields.username.value, saved.savedAccount);

const interactive = form();
Object.assign(interactive.page, saved);
interactive.page.window.__scuUserInteracted = true;
assert.equal(interactive.run(), "manual");
assert.equal(interactive.fields.pwd.value, "");
const captcha = form();
Object.assign(captcha.page, saved);
captcha.fields.validCode = new Input("text");
assert.equal(captcha.run(), "manual");
assert.equal(captcha.fields.pwd.value, saved.savedPassword);
assert.equal(captcha.clicks(), 0);
console.log("Portal autofill checks passed.");
