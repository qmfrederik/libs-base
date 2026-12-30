#import <Foundation/Foundation.h>
#import "Testing.h"
#import "ObjectTesting.h"


int main()
{
  START_SET("rfc3986")

  struct {
    NSString	*string;
    NSString	*scheme;
    NSString	*user;
    NSString	*password;
    NSString	*host;
    NSString	*port;
    NSString	*path;
    NSString	*query;
    NSString	*fragment;
  } vector[] = {

    { @"//www.w3.org",                          // Just an authority (host name)
      nil, nil, nil, @"www.w3.org", nil,
      @"", nil, nil},
    { @"just/a/relative/path",                  // Just a path
      nil, nil, nil, nil, nil,
      @"just/a/relative/path", nil, nil},
    { @"file:///tmp/rfc1808.txt",
      @"file", nil, nil, @"", nil,
      @"/tmp/rfc1808.txt", nil, nil},
    { @"ftp://ftp.is.co.za/rfc/rfc1808.txt",
      @"ftp", nil, nil, @"ftp.is.co.za", nil,
      @"/rfc/rfc1808.txt", nil, nil},
    { @"http://www.ietf.org/rfc/rfc2396.txt",
      @"http", nil, nil, @"www.ietf.org", nil,
      @"/rfc/rfc2396.txt", nil, nil},
    { @"ldap://[2001:db8::7]/c=GB?objectClass?one",
      @"ldap", nil, nil, @"[2001:db8::7]", nil,
      @"/c=GB", @"objectClass?one", nil},
    { @"mailto:John.Doe@example.com",
      @"mailto", nil, nil, nil, nil,
      @"John.Doe@example.com", nil, nil},
    { @"news:comp.infosystems.www.servers.unix",
      @"news", nil, nil, nil, nil,
      @"comp.infosystems.www.servers.unix", nil, nil},
    { @"tel:+1-816-555-1212",
      @"tel", nil, nil, nil, nil,
      @"+1-816-555-1212", nil, nil},
    { @"telnet://192.0.2.16:80/",
      @"telnet", nil, nil, @"192.0.2.16", @"80",
      @"/", nil, nil},
    { @"urn:oasis:names:specification:docbook:dtd:xml:4.1.2",
      @"urn", nil, nil, nil, nil,
      @"oasis:names:specification:docbook:dtd:xml:4.1.2", nil, nil},

    { @"http://user:password@example.com:80/",
      @"http", @"user", @"password", @"example.com", @"80",
      @"/", nil, nil },
    { @"http://example.com:80/",
      @"http", nil, nil, @"example.com", @"80",
      @"/", nil, nil },
    { @"http://example.com:80?",
      @"http", nil, nil, @"example.com", @"80",
      @"", @"", nil },
    { @"http://example.com",
      @"http", nil, nil, @"example.com", nil,
      @"", nil, nil }

  };
  unsigned	index;

  for (index = 0; index < sizeof(vector)/sizeof(*vector); index++)
    {
      NSURLComponents 	*c;
      const char	*utf8 = [vector[index].string UTF8String];

      c = [NSURLComponents componentsWithString: vector[index].string
		      encodingInvalidCharacters: NO];

      PASS(c != nil,
	"vector[%u] \"%s\" created components instance", index, utf8)

      PASS_EQUAL([c scheme], vector[index].scheme,
	"vector[%u] \"%s\" scheme correct", index, utf8)
      PASS_EQUAL([c percentEncodedUser], vector[index].user,
	"vector[%u] \"%s\" user correct", index, utf8)
      PASS_EQUAL([c percentEncodedPassword], vector[index].password,
	"vector[%u] \"%s\" password correct", index, utf8)
      PASS_EQUAL([c host], vector[index].host,
	"vector[%u] \"%s\" host correct", index, utf8)
      PASS_EQUAL([[c port] description], vector[index].port,
	"vector[%u] \"%s\" port correct", index, utf8)
      PASS_EQUAL([c percentEncodedPath], vector[index].path,
	"vector[%u] \"%s\" path correct", index, utf8)
      PASS_EQUAL([c percentEncodedQuery], vector[index].query,
	"vector[%u] \"%s\" query correct", index, utf8)
      PASS_EQUAL([c percentEncodedFragment], vector[index].fragment,
	"vector[%u] \"%s\" fragment correct", index, utf8)
      PASS_EQUAL([c string], vector[index].string,
	"vector[%u] \"%s\" string correct", index, utf8)
    }

  END_SET("rfc3986")

  START_SET("rfc3986 reference resolution")

  /* The examples of RFC 3986, section 5.4
   */
  struct {
    NSString	*reference;
    NSString	*target;
  } example[] = {
    { @"g:h", @"g:h" },
    { @"g", @"http://a/b/c/g" },
    { @"./g", @"http://a/b/c/g" },
    { @"g/", @"http://a/b/c/g/" },
    { @"/g", @"http://a/g" },
    { @"//g", @"http://g" },
    { @"?y", @"http://a/b/c/d;p?y" },
    { @"g?y", @"http://a/b/c/g?y" },
    { @"#s", @"http://a/b/c/d;p?q#s" },
    { @"g#s", @"http://a/b/c/g#s" },
    { @"g?y#s", @"http://a/b/c/g?y#s" },
    { @";x", @"http://a/b/c/;x" },
    { @"g;x", @"http://a/b/c/g;x" },
    { @"g;x?y#s", @"http://a/b/c/g;x?y#s" },
    { @"", @"http://a/b/c/d;p?q" },
    { @".", @"http://a/b/c/" },
    { @"./", @"http://a/b/c/" },
    { @"..", @"http://a/b/" },
    { @"../", @"http://a/b/" },
    { @"../g", @"http://a/b/g" },
    { @"../..", @"http://a/" },
    { @"../../", @"http://a/" },
    { @"../../g", @"http://a/g" },
    { @"../../../g", @"http://a/g" },
    { @"../../../../g", @"http://a/g" },
    { @"/./g", @"http://a/g" },
    { @"/../g", @"http://a/g" },
    { @"g.", @"http://a/b/c/g." },
    { @".g", @"http://a/b/c/.g" },
    { @"g..", @"http://a/b/c/g.." },
    { @"..g", @"http://a/b/c/..g" },
    { @"./../g", @"http://a/b/g" },
    { @"./g/.", @"http://a/b/c/g/" },
    { @"g/./h", @"http://a/b/c/g/h" },
    { @"g/../h", @"http://a/b/c/h" },
    { @"g;x=1/./y", @"http://a/b/c/g;x=1/y" },
    { @"g;x=1/../y", @"http://a/b/c/y" },
    { @"g?y/./x", @"http://a/b/c/g?y/./x" },
    { @"g?y/../x", @"http://a/b/c/g?y/../x" },
    { @"g#s/./x", @"http://a/b/c/g#s/./x" },
    { @"g#s/../x", @"http://a/b/c/g#s/../x" },
    { @"http:g", @"http://a/b/c/g" }
  };
  NSURL		*base = [NSURL URLWithString: @"http://a/b/c/d;p?q"];
  NSURL		*url;
  unsigned	i;

  for (i = 0; i < sizeof(example)/sizeof(*example); i++)
    {
      url = [NSURL URLWithString: example[i].reference relativeToURL: base];
      PASS_EQUAL([url absoluteString], example[i].target,
	"reference \"%s\" resolves", [example[i].reference UTF8String])
    }

  url = [NSURL URLWithString: @"g" relativeToURL: base];
  PASS([url query] == nil && [url parameterString] == nil,
    "a reference with a path does not take the query or parameters of the base")
  url = [NSURL URLWithString: @"../g" relativeToURL: base];
  PASS_EQUAL([url path], @"/b/g", "dot segments are removed from the path")
  PASS_EQUAL([url relativePath], @"../g", "but not from the relative path")
  url = [NSURL URLWithString: @"g"
	       relativeToURL: [NSURL URLWithString: @"http://a/b#f"]];
  PASS_EQUAL([url absoluteString], @"http://a/g",
    "the fragment of the base is not inherited")
  url = [NSURL URLWithString: @"http://h/a/../b" relativeToURL: base];
  PASS_EQUAL([url absoluteString], @"http://h/a/../b",
    "an absolute URL is left as it is")

  END_SET("rfc3986 reference resolution")

  return 0;
}
