/** Implementation for NSHTTPCookieStorage for GNUstep
   Copyright (C) 2006 Software Foundation, Inc.

   Written by:  Richard Frith-Macdonald <rfm@gnu.org>
   Date: 2006
   
   This file is part of the GNUstep Base Library.

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Lesser General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
   
   This library is distributed in the hope that it will be useful,
   but WITHOUT ANY WARRANTY; without even the implied warranty of
   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
   Lesser General Public License for more details.
   
   You should have received a copy of the GNU Lesser General Public
   License along with this library; if not, write to the Free
   Software Foundation, Inc., 31 Milk Street #960789 Boston, MA 02196 USA.
   */ 

#import "common.h"
#define	EXPOSE_NSHTTPCookieStorage_IVARS	1
#import "GSPThread.h"
#import "GSURLPrivate.h"
#import "Foundation/NSSet.h"
#import "Foundation/NSArray.h"
#import "Foundation/NSCharacterSet.h"
#import "Foundation/NSDate.h"
#import "Foundation/NSFileManager.h"
#import "Foundation/NSPathUtilities.h"
#import "Foundation/NSString.h"
#import "Foundation/NSDistributedNotificationCenter.h"
#import "GNUstepBase/NSURL+GNUstepBase.h"

static NSString *objectObserver = @"org.GNUstep.NSHTTPCookieStorage";

// Internal data storage
typedef struct {
  NSHTTPCookieAcceptPolicy	_policy;
  NSMutableArray		*_cookies;
  NSRecursiveLock		*_lock;
} Internal;
 
#define	this	((Internal*)(self->_NSHTTPCookieStorageInternal))
#define	inst	((Internal*)(o->_NSHTTPCookieStorageInternal))

@interface NSHTTPCookieStorage (Private)
- (void) _updateFromCookieStore;
@end

/* RFC 6265 domain matching.  A cookie domain starting with a dot covers the
 * domain and its subdomains, one without is for that host only.
 */
static BOOL
domainMatches(NSString *host, NSString *domain)
{
  host = [host lowercaseString];
  domain = [domain lowercaseString];
  if ([domain hasPrefix: @"."])
    {
      if (NO == GSCookieHostIsAddress(host) && [host hasSuffix: domain])
	{
	  return YES;
	}
      domain = [domain substringFromIndex: 1];
    }
  return [host isEqualToString: domain];
}

/* Whether a response from the host is allowed to set a cookie for domain.
 */
static BOOL
mayUseDomain(NSString *host, NSString *domain)
{
  if (NO == domainMatches(host, domain))
    {
      return NO;
    }
  if ([domain hasPrefix: @"."])
    {
      NSString	*name;

      /* We have no list of public suffixes, but can at least refuse a
       * cookie for a whole top level domain.
       */
      name = [domain stringByTrimmingCharactersInSet:
	[NSCharacterSet characterSetWithCharactersInString: @"."]];
      if ([name rangeOfString: @"."].length == 0
	&& [host caseInsensitiveCompare: name] != NSOrderedSame)
	{
	  return NO;
	}
    }
  return YES;
}

static BOOL
pathMatches(NSString *requestPath, NSString *cookiePath)
{
  NSUInteger	length = [cookiePath length];

  if ([requestPath isEqualToString: cookiePath])
    {
      return YES;
    }
  if (NO == [requestPath hasPrefix: cookiePath])
    {
      return NO;
    }
  return [cookiePath hasSuffix: @"/"]
    || [requestPath characterAtIndex: length] == '/';
}

static NSString *
decodedPath(NSString *path)
{
  NSString	*decoded = [path stringByRemovingPercentEncoding];

  return decoded ? decoded : path;
}

@implementation NSHTTPCookieStorage

static NSHTTPCookieStorage   *storage = nil;
static gs_mutex_t            classLock = GS_MUTEX_INIT_STATIC;

+ (id) allocWithZone: (NSZone*)z
{
  /* This is intended to be a singleton, but having +allocWithZone: return
   * the shared object does mean that code can call alloc followed by init
   * on the existing object, so the -init method needs to check that it is
   * safe by only altering the state of the object first time it is called.
   */
  return RETAIN([self sharedHTTPCookieStorage]);
}

+ (NSHTTPCookieStorage *) sharedHTTPCookieStorage
{
  if (storage == nil)
    {
      GS_MUTEX_LOCK(classLock);
      if (storage == nil)
        {
	  NSHTTPCookieStorage	*o;

	  o = (NSHTTPCookieStorage*)
	    NSAllocateObject(self, 0, NSDefaultMallocZone());
	  o->_NSHTTPCookieStorageInternal = (Internal*)
	    NSZoneCalloc(NSDefaultMallocZone(), 1, sizeof(Internal));
	  o = [o init];
	  storage = o;
	}
      GS_MUTEX_UNLOCK(classLock);
    }
  return storage;
}

- (id) init
{
  /* Protect against someone re-initialising the shared store.
   */
  if (nil == this->_cookies)
    {
      this->_cookies = [NSMutableArray new];
      this->_lock = [NSRecursiveLock new];
      this->_policy = NSHTTPCookieAcceptPolicyAlways;
      [[NSDistributedNotificationCenter defaultCenter] 
	addObserver: self
	selector: @selector(cookiesChangedNotification:)
	name: NSHTTPCookieManagerCookiesChangedNotification
	object: objectObserver];
      [[NSDistributedNotificationCenter defaultCenter] 
	addObserver: self
	selector: @selector(acceptPolicyChangeNotification:)
	name: NSHTTPCookieManagerAcceptPolicyChangedNotification
	object: objectObserver];
      [self _updateFromCookieStore];
    }
  return self;
}

- (void) dealloc
{
  if (this != 0)
    {
      [[NSDistributedNotificationCenter defaultCenter] removeObserver: self];
      RELEASE(this->_cookies);
      RELEASE(this->_lock);
      NSZoneFree([self zone], this);
    }
  DEALLOC
}

- (NSString *) _cookieStorePath
{
  BOOL 		isDir;
  NSString 	*path;
  NSArray 	*dirs;

  dirs = NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, 
    NSUserDomainMask, YES);
  path = [[dirs objectAtIndex: 0] stringByAppendingPathComponent: @"Cookies"];
  if ([[NSFileManager defaultManager] 
    fileExistsAtPath: path isDirectory: &isDir] == NO || isDir == NO)
    {
      BOOL ok;

      ok = [[NSFileManager defaultManager] createDirectoryAtPath: path 
                                     withIntermediateDirectories: YES
                                                      attributes: nil
                                                           error: NULL];
      if (ok == NO)
        return nil; 
    }
  path = [path stringByAppendingPathComponent: @"Cookies.plist"];
  return path;
}

/* Remove all cookies that have expired */
/* FIXME: When will we know that the user session expired? */
- (BOOL) _expireCookies: (BOOL)endUserSession
{
  BOOL 		changed = NO;
  NSDate 	*now = [NSDate date];
  unsigned 	count;

  [this->_lock lock];
  count = [this->_cookies count];
  while (count-- > 0)
    {
      NSHTTPCookie	*ck = [this->_cookies objectAtIndex: count];
      NSDate 		*expDate = [ck expiresDate];

      if ((endUserSession && expDate == nil)
	|| (expDate != nil && [expDate compare: now] != NSOrderedDescending))
        {
          [this->_cookies removeObject: ck];
	  changed = YES;
	}
    }
  [this->_lock unlock];
  return changed;
}

- (void) _setCookieNoNotify: (NSHTTPCookie *)cookie
{
  NSEnumerator 	*ckenum;
  NSHTTPCookie	*ck;
  NSHTTPCookie	*remove_ck;
  NSString 	*name = [cookie name];
  NSString	*path = [cookie path];
  NSString	*domain = [cookie domain];

  NSAssert([cookie isKindOfClass: [NSHTTPCookie class]] == YES,
    NSInvalidArgumentException);
  
  [this->_lock lock];
  ckenum = [this->_cookies objectEnumerator];
  remove_ck = nil;
  while ((ck = [ckenum nextObject]))
    {
      /* The domain must always match, or one site could replace (and so
       * remove) the cookies of another.
       */
      if ([name isEqual: [ck name]] && [path isEqual: [ck path]]
	&& [domain caseInsensitiveCompare: [ck domain]] == NSOrderedSame)
        {
	  remove_ck = ck;
	  break;
	}
    }
  if (remove_ck != nil && cookie != remove_ck)
    {
      [this->_cookies removeObject: remove_ck];
    }
  if (cookie != remove_ck)
    {
      [this->_cookies addObject: cookie];
    }
  [this->_lock unlock];
}

- (void) _updateFromCookieStore
{
  int 		i;
  NSArray 	*properties;
  NSString 	*path = [self _cookieStorePath];

  if (path == nil)
    {
      return;
    }
  properties = nil;
  NS_DURING
    if (YES == [[NSFileManager defaultManager] fileExistsAtPath: path])
      {
        properties = [[NSString stringWithContentsOfFile: path] propertyList];
      }
  NS_HANDLER
    NSLog(@"NSHTTPCookieStorage: Error reading cookies plist");
  NS_ENDHANDLER
  if (properties)
    {
      [this->_lock lock];
      for (i = 0; i < [properties count]; i++)
	{
	  NSDictionary *props;
	  NSHTTPCookie *cookie;

	  props = [properties objectAtIndex: i];
	  cookie = [NSHTTPCookie cookieWithProperties: props];
	  [self _setCookieNoNotify: cookie];
	}
      [this->_lock unlock];
    }
}

- (void) _updateToCookieStore
{
  int 			i;
  int			count;
  NSMutableArray 	*properties;
  NSString 		*path = [self _cookieStorePath];

  if (path == nil)
    {
      return;
    }
  [this->_lock lock];
  count = [this->_cookies count];
  properties = [NSMutableArray arrayWithCapacity: count];
  for (i = 0; i < count; i++) 
    {
      [properties addObject: [[this->_cookies objectAtIndex: i] properties]];
    }
  [this->_lock unlock];
  [properties writeToFile: path atomically: YES];
}

- (void) _doExpireUpdateAndNotify
{
  [self _expireCookies: NO];
  [self _updateToCookieStore];
  [[NSDistributedNotificationCenter defaultCenter] 
    postNotificationName: NSHTTPCookieManagerCookiesChangedNotification
    object: objectObserver];
}

- (void) cookiesChangedNotification: (NSNotification *)note
{
  if ([note object] == self)
    return;
  [self _updateFromCookieStore];
}

- (void) acceptPolicyChangeNotification: (NSNotification *)note
{
  if ([note object] == self)
    return;
  /* FIXME: Do we need a common place to store the policy? */
}

- (NSHTTPCookieAcceptPolicy) cookieAcceptPolicy
{
  return this->_policy;
}

- (NSArray *) cookies
{
  NSArray	*array;

  [this->_lock lock];
  array =[this->_cookies copy];
  [this->_lock unlock];
  return AUTORELEASE(array);
}

- (NSArray *) cookiesForURL: (NSURL *)URL
{
  NSMutableArray 	*a = [NSMutableArray array];
  NSEnumerator 		*ckenum;
  NSHTTPCookie 		*cookie;
  NSString 		*host = [URL host];
  NSString 		*scheme = [[URL scheme] lowercaseString];
  NSString 		*path;
  NSDate 		*now;
  BOOL 			secure;

  if (host == nil)
    {
      return a;
    }
  secure = [scheme isEqualToString: @"https"]
    || [scheme isEqualToString: @"wss"];
  path = decodedPath([URL pathWithEscapes]);
  if ([path length] == 0)
    {
      path = @"/";
    }
  now = [NSDate date];

  [this->_lock lock];
  ckenum = [this->_cookies objectEnumerator];
  while ((cookie = [ckenum nextObject]))
    {
      NSDate	*expires = [cookie expiresDate];

      if (NO == domainMatches(host, [cookie domain])
	|| ([cookie isSecure] && NO == secure)
	|| NO == pathMatches(path, decodedPath([cookie path])))
	{
	  continue;
	}
      if ([expires isKindOfClass: [NSDate class]]
	&& [expires compare: now] != NSOrderedDescending)
	{
	  continue;
	}
      [a addObject: cookie];
    }
  [this->_lock unlock];
  return a;
}

- (void) deleteCookie: (NSHTTPCookie *)cookie
{
  [this->_lock lock];
  if ([this->_cookies indexOfObject: cookie] != NSNotFound)
    {
      [this->_cookies removeObject: cookie];
      [self _doExpireUpdateAndNotify];
    }
  else
    {
      NSDebugMLog(@"NSHTTPCookieStorage:"
	@" trying to delete a cookie that is not in the storage");
    }
  [this->_lock unlock];
}

- (void) setCookie: (NSHTTPCookie *)cookie
{
  if (this->_policy == NSHTTPCookieAcceptPolicyNever)
    return;
  [self _setCookieNoNotify: cookie];
  [self _doExpireUpdateAndNotify];
}

- (void) setCookieAcceptPolicy: (NSHTTPCookieAcceptPolicy)cookieAcceptPolicy
{
  this->_policy = cookieAcceptPolicy;
  [[NSDistributedNotificationCenter defaultCenter] 
    postNotificationName: NSHTTPCookieManagerAcceptPolicyChangedNotification
    object: objectObserver];
}

- (void) setCookies: (NSArray *)cookies
	     forURL: (NSURL *)URL
    mainDocumentURL: (NSURL *)mainDocumentURL
{
  BOOL     changed = NO;
  unsigned count = [cookies count];

  if (count == 0 || this->_policy == NSHTTPCookieAcceptPolicyNever)
    return;

  while (count-- > 0)
    {
      NSHTTPCookie	*ck = [cookies objectAtIndex: count];

      if (URL != nil && NO == mayUseDomain([URL host], [ck domain]))
	{
	  continue;
	}
      if (this->_policy == NSHTTPCookieAcceptPolicyOnlyFromMainDocumentDomain)
	{
	  NSString	*main = [mainDocumentURL host];

	  if (main == nil || NO == domainMatches([URL host],
	    [@"." stringByAppendingString: main]))
	    {
	      continue;
	    }
	}
      [self _setCookieNoNotify: ck];
      changed = YES;
    }
  if (changed)
    [self _doExpireUpdateAndNotify];
}

@end

