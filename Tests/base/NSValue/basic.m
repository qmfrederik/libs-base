#import <Foundation/Foundation.h>
#import "Testing.h"
#import "ObjectTesting.h"

int main()
{
  NSAutoreleasePool   *arp = [NSAutoreleasePool new];
  NSValue *testObj;

//  test_alloc_only(@"NSValue");

  int val = 5;
  int out;
  testObj = [NSValue valueWithBytes: &val objCType: @encode(int)];
  [testObj getValue: &out];
  PASS_EQUAL(val, out, "NSValue -getValue returned the same integer");

  NSRange range_val = NSMakeRange(1, 1);
  NSRange range_out;
  testObj = [NSValue valueWithBytes: &range_val objCType: @encode(NSRange)];
  [testObj getValue: &range_out];
  PASS(NSEqualRanges(range_val, range_out), "NSValue -getValue returned the same NSRange");
  range_out = [testObj rangeValue];
  PASS(NSEqualRanges(range_val, range_out), "NSValue -rangeValue returned the same NSRange");

  START_SET("keyed archiving")
    NSEdgeInsets	insets = {1.5, 2.5, 3.5, 4.5};
    NSValue		*values[] = {
      [NSValue valueWithRange: NSMakeRange(1, 2)],
      [NSValue valueWithRange: NSMakeRange(NSNotFound, NSNotFound)],
      [NSValue valueWithPoint: NSMakePoint(1234567.5, -0.25)],
      [NSValue valueWithSize: NSMakeSize(1234567.5, 2)],
      [NSValue valueWithRect: NSMakeRect(1, 2, 1234567.5, 4)],
      [NSValue valueWithEdgeInsets: insets]
    };
    const char		*names[] = {
      "range", "large range", "point", "size", "rect", "edge insets"
    };
    unsigned		i;

    for (i = 0; i < sizeof(values) / sizeof(*values); i++)
      {
	NSValue	*read;

	read = [NSKeyedUnarchiver unarchiveObjectWithData:
	  [NSKeyedArchiver archivedDataWithRootObject: values[i]]];
	PASS_EQUAL(read, values[i], "%s survives keyed archiving", names[i])
      }
  END_SET("keyed archiving")

  [arp release]; arp = nil;
  return 0;
}
