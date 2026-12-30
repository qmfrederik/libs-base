#import <Foundation/Foundation.h>
#import "Testing.h"

#if	defined(GNUSTEP)
#import		<GNUstepBase/GSObjCRuntime.h>
#else
#include        <objc/runtime.h>
#endif

static Class
lookUp(NSString *name)
{
  Class	c = [NSObject class];

  NS_DURING
    c = NSClassFromString(name);
  NS_HANDLER
    NSLog(@"%@", localException);
  NS_ENDHANDLER
  return c;
}

int
main(void)
{
  START_SET("NSClassFromString")
    unichar	nul[] = { 'N', 'S', 'O', 'b', 'j', 'e', 'c', 't', 0, 'x' };
    NSMutableData	*data;
    NSString	*name;
    Class	c;

    PASS(lookUp(@"NSObject") == [NSObject class], "finds NSObject")
    PASS(lookUp(nil) == Nil, "returns Nil for nil")
    PASS(lookUp(@"\u00c9l\u00e9phant") == Nil,
      "returns Nil for an unknown accented name")
    PASS(lookUp(@"\u30af\u30e9\u30b9") == Nil,
      "returns Nil for an unknown CJK name")
    PASS(lookUp(@"\U0001F418") == Nil, "returns Nil for an unknown emoji name")
    PASS(lookUp([NSString stringWithCharacters: nul length: 10]) == Nil,
      "returns Nil for a name with an embedded NUL")

    c = objc_allocateClassPair([NSObject class], "Test\xc3\xa9" "Class", 0);
    objc_registerClassPair(c);
    PASS(lookUp(@"Test\u00e9Class") == c, "finds a class with a non-ASCII name")

    /* Larger than the stack of any thread. */
    data = [NSMutableData dataWithLength: 16 * 1024 * 1024];
    memset([data mutableBytes], 'a', [data length]);
    name = [[[NSString alloc] initWithData: data
				  encoding: NSASCIIStringEncoding] autorelease];
    PASS(lookUp(name) == Nil, "returns Nil for a very long name")
  END_SET("NSClassFromString")
  return 0;
}
