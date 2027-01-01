#import <AppKit/AppKit.h>
#include "shell.h"

#if !__has_feature(objc_arc)
#error "c_flags did not arrive"
#endif

int shell_name_length(void) {
  @autoreleasepool {
    NSImage *image = [[NSImage alloc] initWithSize:NSMakeSize(1, 1)];
    [image setName:@"viewer"];
    return (int)[[image name] length];
  }
}
