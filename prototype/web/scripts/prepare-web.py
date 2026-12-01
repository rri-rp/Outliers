"""Prepare the private static web bundle from a clean Godot export."""
from pathlib import Path
import gzip
import re

out = Path(__file__).resolve().parents[1] / "dist"
html = (out / "index.html").read_text()
wasm = out / "index.wasm"
data = wasm.read_bytes()
assert data[:8] == b'\0asm\1\0\0\0'
(out / "engine.wasm.gz.bin").write_bytes(gzip.compress(data, 6, mtime=0))
wasm.unlink()
html = re.sub(r'<link rel="(?:icon|apple-touch-icon)"[^>]+>\s*', '', html)
html = html.replace('<script src="index.js"></script>', '''
''' + (Path(__file__).with_name("phone-dock.html")).read_text() + '''
<script>
const nativeFetch = globalThis.fetch.bind(globalThis);
globalThis.fetch = (input, init) => {
 const href = new URL(input instanceof Request ? input.url : input, document.baseURI);
 if (href.origin !== location.origin || !href.pathname.endsWith('/index.wasm')) {
  return nativeFetch(input, init);
 }
 const file = new URL('engine.wasm.gz.bin', href);
 return nativeFetch(file, init).then(r => {
  if (!r.ok) throw new Error('Could not fetch the Outliers engine (' + r.status + ').');
  if (!globalThis.DecompressionStream) throw new Error('Please use a current browser to start Outliers.');
  return new Response(r.body.pipeThrough(new DecompressionStream('gzip')), {
   headers: {'Content-Type':'application/wasm','Content-Length':'WASM_SIZE'}
  });
 });
};
</script>
<script src="index.js"></script>'''.replace("WASM_SIZE", str(len(data))))
html = html.replace("setStatusMode('hidden');", "setStatusMode('hidden'); window.outliersPhoneReady?.();")
assert 'const nativeFetch' in html and 'outliersPhoneReady' in html
(out / "index.html").write_text(html)
