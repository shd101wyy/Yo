// What a macOS program with C of its own is linked with, when this machine has
// OpenSSL (`_openssl_if_used_words`, src/cli.yo). A library that an object
// asks for in this way is named in the program only if the program uses it.
// `-dead_strip_dylibs` would ask the same of every library and framework of
// the command, those that the program finds at run time too.
.linker_option "-lssl"
.linker_option "-lcrypto"
