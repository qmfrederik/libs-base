#import "ObjectTesting.h"
#import <Foundation/NSAutoreleasePool.h>
#import <Foundation/NSUserDefaults.h>

int main()
{
  START_SET("NSUserDefaults basic")
  NSUserDefaults	*defs = AUTORELEASE([NSUserDefaults new]);
  NSArray		*a;

  test_NSObject(@"NSUserDefaults", [NSArray arrayWithObject: defs]); 

  defs = [NSUserDefaults standardUserDefaults];
  [defs setDouble: (double)42.42 forKey: @"aDouble"];
  PASS(EQ((double)42.42, [defs doubleForKey: @"aDouble"]),
    "can store double");

  a = [defs arrayForKey: @"NSLanguages"];
  PASS(a != nil, "NSLanguages array exists")
NSLog(@"NSLanguages: %@", a);

  [defs setObject: [NSNumber numberWithInt: 42] forKey: @"aValue"];
  PASS_EQUAL([defs stringForKey: @"aValue"], @"42",
    "-stringForKey: returns an integer as a string")
  [defs setDouble: 1.5 forKey: @"aValue"];
  PASS_EQUAL([defs stringForKey: @"aValue"], @"1.5",
    "-stringForKey: returns a double as a string")
  [defs setBool: YES forKey: @"aValue"];
  PASS_EQUAL([defs stringForKey: @"aValue"], @"1",
    "-stringForKey: returns YES as 1")
  [defs setBool: NO forKey: @"aValue"];
  PASS_EQUAL([defs stringForKey: @"aValue"], @"0",
    "-stringForKey: returns NO as 0")
  [defs setObject: [NSArray arrayWithObject: @"a"] forKey: @"aValue"];
  PASS([defs stringForKey: @"aValue"] == nil,
    "-stringForKey: returns nil for an array")
  [defs removeObjectForKey: @"aValue"];
  [defs removeObjectForKey: @"aDouble"];

  END_SET("NSUserDefaults basic")
  return 0;
}
