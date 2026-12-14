///|
async fn main {
  guard @env.args() is [_, file, digest, output] &&
    @fs.file_size(file) <= 32_000_000L else {
    fail(
      "Expected a bounded research archive, its reviewed SHA-256 and a fresh prompt path",
    )
  }
  let (lines, summary) = prepare(@fs.read_binary(file), digest)
  @fs.write_text(output, lines, create_mode=CreateNew, permission=0o600)
  println(summary.stringify())
}
