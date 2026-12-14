///|
async fn main {
  guard @env.args() is [_, file, digest, output, .. mode] &&
    (mode is [] || mode is ["--probe"]) &&
    @fs.file_size(file) <= 32_000_000L else {
    fail(
      "Expected a bounded research archive, its reviewed SHA-256 and a fresh prompt path",
    )
  }
  let data = @fs.read_binary(file)
  let (lines, summary, archive) = prepare(data, digest)
  if mode is ["--probe"] {
    let report = probe_inputs(
      archive.examples,
      archive.conclusions,
      digest,
      archive.panel,
    )
    let text = report.stringify()
    @fs.write_text(output, text, create_mode=CreateNew, permission=0o600)
    println(@publication_fs.sha256_bytes(@utf8.encode(text)).as_string())
    return
  }
  @fs.write_text(output, lines, create_mode=CreateNew, permission=0o600)
  println(summary.stringify())
}
