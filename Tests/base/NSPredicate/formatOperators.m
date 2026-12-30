/* The format a predicate describes itself with has to parse back to the same
   predicate, since that is how a predicate is passed around as text.
*/
#import <Foundation/NSAutoreleasePool.h>
#import <Foundation/NSComparisonPredicate.h>
#import <Foundation/NSPredicate.h>
#import <Foundation/NSString.h>
#import <Foundation/NSValue.h>
#import "ObjectTesting.h"

static NSString *
formatOf(NSString *format)
{
  return [[NSPredicate predicateWithFormat: format] predicateFormat];
}

int
main(int argc, char **argv)
{
  NSAutoreleasePool *arp = [NSAutoreleasePool new];
  NSPredicate *p;

  PASS_EQUAL(formatOf(@"a < 1"), @"a < 1", "a less than describes itself");
  PASS_EQUAL(formatOf(@"a <= 1"), @"a <= 1",
             "a less than or equal describes itself");
  PASS_EQUAL(formatOf(@"a > 1"), @"a > 1",
             "a greater than describes itself");
  PASS_EQUAL(formatOf(@"a >= 1"), @"a >= 1",
             "a greater than or equal describes itself");
  PASS_EQUAL(formatOf(@"a = 1"), @"a = 1", "an equal describes itself");
  PASS_EQUAL(formatOf(@"a != 1"), @"a != 1", "a not equal describes itself");

  /* The description has to mean what the predicate means. */
  p = [NSPredicate predicateWithFormat: @"%@ > %@",
    [NSNumber numberWithInt: 1], [NSNumber numberWithInt: 1]];
  PASS([p evaluateWithObject: nil] == NO, "one is not greater than one");
  PASS([[NSPredicate predicateWithFormat: [p predicateFormat]]
         evaluateWithObject: nil] == NO,
       "and neither is it read back from the description");

  /* Collections are written in braces, with each element as an expression. */
  PASS_EQUAL(formatOf(@"ANY x.y IN {1, 2}"), @"ANY x.y IN {1, 2}",
    "an aggregate describes itself");
  PASS_EQUAL(formatOf(@"a IN {}"), @"a IN {}",
    "an empty aggregate describes itself");
  p = [NSPredicate predicateWithFormat: @"%@ IN %@", @"a b",
    [NSArray arrayWithObjects: @"a b", @"c", nil]];
  PASS_EQUAL([p predicateFormat], @"\"a b\" IN {\"a b\", \"c\"}",
    "the strings of an array argument are quoted");
  PASS([[NSPredicate predicateWithFormat: [p predicateFormat]]
    evaluateWithObject: nil],
    "a string is found in the array read back from the description");
  p = [NSComparisonPredicate
    predicateWithLeftExpression: [NSExpression expressionForKeyPath: @"a"]
    rightExpression: [NSExpression expressionForAggregate:
      [NSArray arrayWithObject:
        [NSExpression expressionForConstantValue: @"b"]]]
    modifier: NSDirectPredicateModifier
    type: NSInPredicateOperatorType
    options: 0];
  PASS_EQUAL([p predicateFormat], @"a IN {\"b\"}",
    "an aggregate expression is written in braces");
  PASS_EQUAL(formatOf(@"ALL a > 1"), @"ALL a > 1",
    "the ALL modifier is separated from what follows it");

  [arp release];
  return 0;
}
