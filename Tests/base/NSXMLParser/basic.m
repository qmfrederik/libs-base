#import "ObjectTesting.h"
#import <Foundation/NSAutoreleasePool.h>
#import <Foundation/NSData.h>
#import <Foundation/NSError.h>
#import <Foundation/NSString.h>
#import <Foundation/NSXMLParser.h>
#import "GNUstepBase/GSConfig.h"
int main()
{
  START_SET("NSXMLParser basic")
  NSXMLParser           *parser;
  Class                 c = NSClassFromString(@"GSSloppyXMLParser");

  parser = [c new];
  test_alloc(@"GSSloppyXMLParser");
  test_NSObject(@"GSSloppyXMLParser", [NSArray arrayWithObject: parser]);
  DESTROY(parser);

  parser = [NSXMLParser new];
  test_alloc(@"NSXMLParser");
  test_NSObject(@"NSXMLParser", [NSArray arrayWithObject: parser]);
  DESTROY(parser);

  END_SET("NSXMLParser basic")

  START_SET("NSXMLParser error codes")
#if !GS_USE_LIBXML
  SKIP("library built without libxml2")
#else
  struct {
    NSString	*xml;
    NSInteger	code;
  } example[] = {
    { @"<r><a></r>", NSXMLParserTagNameMismatchError },
    { @"<r>&nope;</r>", NSXMLParserUndeclaredEntityError },
    { @"<x:r><a></x:r>", NSXMLParserTagNameMismatchError }
  };
  unsigned	i;

  for (i = 0; i < sizeof(example)/sizeof(*example); i++)
    {
      NSXMLParser	*parser;
      NSError		*error;

      parser = [[NSXMLParser alloc] initWithData:
	[example[i].xml dataUsingEncoding: NSUTF8StringEncoding]];
      PASS([parser parse] == NO, "example %u does not parse", i)
      error = [parser parserError];
      PASS_EQUAL([error domain], NSXMLParserErrorDomain,
	"example %u has a parser error", i)
      PASS([error code] == example[i].code,
	"example %u reports what is wrong", i)
      DESTROY(parser);
    }
#endif
  END_SET("NSXMLParser error codes")

  return 0;
}
