#import <Foundation/Foundation.h>
#import "Testing.h"
#import "ObjectTesting.h"

static NSUserDefaults *
suiteNamed(NSString *name)
{
  return AUTORELEASE([[NSUserDefaults alloc] initWithSuiteName: name]);
}

int
main()
{
  START_SET("NSUserDefaults suite")
  NSString		*name = @"NSUserDefaultsSuiteTest";
  NSString		*key = @"GSSuiteTestKey";
  NSString		*appKey = @"GSSuiteTestAppKey";
  NSUserDefaults	*std = [NSUserDefaults standardUserDefaults];
  NSUserDefaults	*suite;

  suite = suiteNamed(name);
  PASS(suite != nil && suite != std, "a suite can be created")
  [suite setObject: @"value" forKey: key];
  PASS_EQUAL([suite stringForKey: key], @"value", "the suite keeps a value")
  [std synchronize];
  PASS([std objectForKey: key] == nil,
    "the value is not visible in the standard defaults")
  PASS_EQUAL([[std persistentDomainForName: name] objectForKey: key], @"value",
    "the value is stored in the domain of the suite")

  ENTER_POOL
  [suiteNamed(name) setObject: @"kept" forKey: key];
  LEAVE_POOL
  PASS_EQUAL([suiteNamed(name) stringForKey: key], @"kept",
    "a value outlives the instance which set it")

  [suiteNamed(name) removeObjectForKey: key];
  PASS([suiteNamed(name) objectForKey: key] == nil,
    "a value can be removed from a suite")

  [std setObject: @"app" forKey: appKey];
  [std synchronize];
  PASS([suiteNamed(name) objectForKey: appKey] == nil,
    "a suite does not search the domain of the application")
  [std removeObjectForKey: appKey];
  [std synchronize];

  suite = suiteNamed(name);
  [suite registerDefaults:
    [NSDictionary dictionaryWithObject: @"registered" forKey: key]];
  PASS_EQUAL([suite stringForKey: key], @"registered",
    "a suite searches the registration domain")

  suite = suiteNamed(nil);
  [suite setObject: @"nil" forKey: appKey];
  PASS_EQUAL([suite stringForKey: appKey], @"nil",
    "a nil suite name gives the defaults of the application")
  [std synchronize];
  PASS_EQUAL([std stringForKey: appKey], @"nil",
    "which the standard defaults see")
  [std removeObjectForKey: appKey];

  PASS(suiteNamed(NSGlobalDomain) == nil,
    "the global domain is not a suite name")
  PASS(suiteNamed([[NSProcessInfo processInfo] processName]) == nil,
    "the application's own domain is not a suite name")

  [std removePersistentDomainForName: name];
  [std synchronize];

  END_SET("NSUserDefaults suite")
  return 0;
}
