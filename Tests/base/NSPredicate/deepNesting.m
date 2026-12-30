/**
 *  A very deeply nested format string raises an exception, rather than
 *  exhausting the stack.
 */
#import <Foundation/Foundation.h>
#import "Testing.h"
#import "ObjectTesting.h"

/* The part repeated count times, followed by the middle and then the closing
 * part repeated as often.
 */
static NSString *
nested(NSString *open, NSString *middle, NSString *close, unsigned count)
{
  NSMutableString	*s = [NSMutableString string];
  unsigned		i;

  for (i = 0; i < count; i++)
    {
      [s appendString: open];
    }
  [s appendString: middle];
  for (i = 0; i < count; i++)
    {
      [s appendString: close];
    }
  return s;
}

int
main()
{
  START_SET("NSPredicate deep nesting")
    NSString	*format;
    NSPredicate	*p;

    format = nested(@"(", @"1 == 1", @")", 200);
    p = [NSPredicate predicateWithFormat: format];
    PASS([p evaluateWithObject: nil], "200 nested predicates are parsed");

    format = [NSString stringWithFormat: @"%@ == 1",
      nested(@"sum(", @"1", @")", 200)];
    PASS_RUNS([NSPredicate predicateWithFormat: format],
      "200 nested expressions are parsed");

    format = nested(@"(1 == 1) AND ", @"1 == 1", @"", 2000);
    PASS_RUNS([NSPredicate predicateWithFormat: format],
      "many groups which are not nested are parsed");

    format = nested(@"(", @"1 == 1", @"", 100000);
    PASS_EXCEPTION([NSPredicate predicateWithFormat: format],
      NSInvalidArgumentException, "deeply nested groups are rejected");

    format = nested(@"NOT ", @"1 == 1", @"", 100000);
    PASS_EXCEPTION([NSPredicate predicateWithFormat: format],
      NSInvalidArgumentException, "deeply nested negations are rejected");

    format = nested(@"-(", @"1", @"", 100000);
    PASS_EXCEPTION([NSExpression expressionWithFormat: format],
      NSInvalidArgumentException, "deeply nested expressions are rejected");

    format = nested(@"{", @"1", @"}", 100000);
    PASS_EXCEPTION([NSExpression expressionWithFormat: format],
      NSInvalidArgumentException, "deeply nested aggregates are rejected");

  END_SET("NSPredicate deep nesting")
  return 0;
}
