/// Only used in browsers. On phones the backup goes through the share sheet.
void downloadTextFile(String fileName, String content) {
  throw UnsupportedError('Downloading a file is only available on the web.');
}
