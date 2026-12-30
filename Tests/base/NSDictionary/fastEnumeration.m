/* Fast enumeration of dictionary subclasses which implement only the primitive
 * methods.
 */
#import <Foundation/Foundation.h>
#import "Testing.h"

@interface	WrappingDictionary : NSDictionary
{
  NSDictionary	*backing;
}
- (id) initWithBacking: (NSDictionary*)dictionary;
@end

@implementation	WrappingDictionary
- (id) initWithBacking: (NSDictionary*)dictionary
{
  if (nil != (self = [super init]))
    {
      backing = [dictionary retain];
    }
  return self;
}
- (void) dealloc
{
  [backing release];
  [super dealloc];
}
- (NSUInteger) count
{
  return [backing count];
}
- (id) objectForKey: (id)key
{
  return [backing objectForKey: key];
}
- (NSEnumerator*) keyEnumerator
{
  return [backing keyEnumerator];
}
@end

@interface	WrappingMutableDictionary : NSMutableDictionary
{
  NSMutableDictionary	*backing;
}
- (id) initWithBacking: (NSDictionary*)dictionary;
@end

@implementation	WrappingMutableDictionary
- (id) initWithBacking: (NSDictionary*)dictionary
{
  if (nil != (self = [super init]))
    {
      backing = [dictionary mutableCopy];
    }
  return self;
}
- (void) dealloc
{
  [backing release];
  [super dealloc];
}
- (NSUInteger) count
{
  return [backing count];
}
- (id) objectForKey: (id)key
{
  return [backing objectForKey: key];
}
- (NSEnumerator*) keyEnumerator
{
  return [backing keyEnumerator];
}
- (void) setObject: (id)object forKey: (id)key
{
  [backing setObject: object forKey: key];
}
- (void) removeObjectForKey: (id)key
{
  [backing removeObjectForKey: key];
}
@end

/* Whether for...in sees each key of a wrapper of count keys exactly once. */
static BOOL
enumerates(Class class, NSUInteger count)
{
  NSMutableDictionary	*plain = [NSMutableDictionary dictionary];
  NSCountedSet		*seen = [NSCountedSet set];
  NSUInteger		total = 0;
  NSUInteger		i;
  id			wrapper;

  for (i = 0; i < count; i++)
    {
      [plain setObject: @"value"
		forKey: [NSNumber numberWithUnsignedInteger: i]];
    }
  wrapper = [[[class alloc] initWithBacking: plain] autorelease];

  NS_DURING
    {
      for (id key in wrapper)
	{
	  /* A pool in the loop must not destroy what the next batch needs. */
	  NSAutoreleasePool	*pool = [NSAutoreleasePool new];

	  [seen addObject: key];
	  total++;
	  [pool release];
	}
    }
  NS_HANDLER
    {
      NSLog(@"%@", localException);
      return NO;
    }
  NS_ENDHANDLER

  return total == count
    && [seen isEqualToSet: [NSSet setWithArray: [plain allKeys]]];
}

int
main(void)
{
  START_SET("NSDictionary subclass fast enumeration")
    Class	c[2];
    int		i;

    c[0] = [WrappingDictionary class];
    c[1] = [WrappingMutableDictionary class];
    for (i = 0; i < 2; i++)
      {
	PASS(enumerates(c[i], 0), "enumerates an empty %s",
	  [NSStringFromClass(c[i]) UTF8String])
	PASS(enumerates(c[i], 1), "enumerates one key of a %s",
	  [NSStringFromClass(c[i]) UTF8String])
	PASS(enumerates(c[i], 100), "enumerates many keys of a %s",
	  [NSStringFromClass(c[i]) UTF8String])
      }
  END_SET("NSDictionary subclass fast enumeration")
  return 0;
}
