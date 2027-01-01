ObjC.import("Foundation");
function run(argv) {
  const out = [];
  for (const u of argv) {
    try {
      const err = Ref();
      const s = $.NSString.stringWithContentsOfURLEncodingError($.NSURL.URLWithString(u), 4, err);
      out.push(u + " => " + (s.isNil() ? "ERR " + ObjC.unwrap(err[0].domain) + " " + err[0].code + " " + ObjC.unwrap(err[0].localizedDescription) : "OK " + ObjC.unwrap(s).slice(0, 60)));
    } catch (e) { out.push(u + " => EXC " + e); }
  }
  return out.join("\n");
}
