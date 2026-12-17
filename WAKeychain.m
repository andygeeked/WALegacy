// Copyright (c) 2026 AndyOldTech (andygeeked). All Rights Reserved.
#import "WAKeychain.h"
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>

static NSError *KCError(OSStatus st, NSString *what) {
  NSString *msg = [NSString stringWithFormat:@"Keychain: %@ non riuscito (OSStatus %d).", what, (int)st];
  return [NSError errorWithDomain:NSOSStatusErrorDomain code:st
                         userInfo:[NSDictionary dictionaryWithObject:msg forKey:NSLocalizedDescriptionKey]];
}

// In-memory copy of every item, filled on the first read (or write). The login is read very often (every save of the chats, every tab switch, every
// "is there a login" check) and, on devices where the Keychain refuses this app (missing entitlement, seen on iOS 6/7/9), every read used to cost two failed
// round trips to securityd plus a rewrite of the backup file ON THE MAIN THREAD: that is what made the app stutter and freeze on some phones.
static NSMutableDictionary *sKCCache = nil;
static NSString *CacheKey(NSString *account, NSString *service) { return [NSString stringWithFormat:@"%@\n%@", service, account]; }
static NSData *CacheGet(NSString *account, NSString *service) {
  @synchronized([WAKeychain class]) { return [sKCCache objectForKey:CacheKey(account, service)]; }
}
static void CachePut(NSString *account, NSString *service, NSData *d) {
  @synchronized([WAKeychain class]) {
    if (!sKCCache) sKCCache = [NSMutableDictionary dictionary];
    if (d) [sKCCache setObject:d forKey:CacheKey(account, service)]; else [sKCCache removeObjectForKey:CacheKey(account, service)];
  }
}

// Backup copy of each item in the app's Documents (file protection until first unlock). The Keychain can be lost when the app is
// re-signed / re-installed with a different identity while Documents survives: without this copy the login would vanish and the
// "Welcome" screen would come back.
static NSString *BackupPath(NSString *account, NSString *service) {
  NSMutableString *n = [NSMutableString stringWithString:@".kc_"]; NSString *raw = [NSString stringWithFormat:@"%@_%@", service, account]; NSUInteger i;
  for (i = 0; i < [raw length]; i++) { unichar c = [raw characterAtIndex:i]; if ((c >= '0' && c <= '9') || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) [n appendFormat:@"%C", c]; else [n appendString:@"_"]; }
  NSString *dir = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) objectAtIndex:0];
  return [dir stringByAppendingPathComponent:n];
}

@implementation WAKeychain

+ (NSMutableDictionary *)queryForAccount:(NSString *)account service:(NSString *)service {
  return [NSMutableDictionary dictionaryWithObjectsAndKeys:
    (__bridge id)kSecClassGenericPassword, (__bridge id)kSecClass,
    service, (__bridge id)kSecAttrService,
    account, (__bridge id)kSecAttrAccount, nil];
}

+ (BOOL)setData:(NSData *)data account:(NSString *)account service:(NSString *)service error:(NSError **)error {
  if (!data || !account || !service) {
    if (error) *error = KCError(errSecParam, @"parametri non validi");
    return NO;
  }
  if (![data writeToFile:BackupPath(account, service) options:NSDataWritingAtomic | NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:NULL])
    [data writeToFile:BackupPath(account, service) options:NSDataWritingAtomic error:NULL];     // devices without data protection (older iPads) refuse the protected write: keep the copy anyway
  CachePut(account, service, data);
  NSMutableDictionary *add = [self queryForAccount:account service:service];
  [add setObject:data forKey:(__bridge id)kSecValueData];
  [add setObject:(__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly forKey:(__bridge id)kSecAttrAccessible];
  OSStatus st = SecItemAdd((__bridge CFDictionaryRef)add, NULL);

  if (st == errSecDuplicateItem) {
    NSDictionary *changes = [NSDictionary dictionaryWithObjectsAndKeys:
      data, (__bridge id)kSecValueData,
      (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, (__bridge id)kSecAttrAccessible, nil];
    st = SecItemUpdate((__bridge CFDictionaryRef)[self queryForAccount:account service:service],
                       (__bridge CFDictionaryRef)changes);
    if (st != errSecSuccess) {                                                // update refused (item from an older build): replace it
      SecItemDelete((__bridge CFDictionaryRef)[self queryForAccount:account service:service]);
      st = SecItemAdd((__bridge CFDictionaryRef)add, NULL);
    }
    if (st != errSecSuccess) { if (error) *error = KCError(st, @"SecItemUpdate"); return NO; }
    return YES;
  }
  if (st != errSecSuccess) { if (error) *error = KCError(st, @"SecItemAdd"); return NO; }
  return YES;
}

+ (NSData *)dataForAccount:(NSString *)account service:(NSString *)service error:(NSError **)error {
  NSData *hit = CacheGet(account, service); if (hit) return hit;
  NSMutableDictionary *q = [self queryForAccount:account service:service];
  [q setObject:(__bridge id)kCFBooleanTrue forKey:(__bridge id)kSecReturnData];
  [q setObject:(__bridge id)kSecMatchLimitOne forKey:(__bridge id)kSecMatchLimit];
  CFTypeRef out = NULL;
  OSStatus st = SecItemCopyMatching((__bridge CFDictionaryRef)q, &out);
  if (st == errSecSuccess && out) {
    // setData: writes the file copy first and the Keychain second. After an app update the Keychain item can become read-only for the new build,
    // so it keeps the OLD login while the file has the newest: the old one is refused by WhatsApp (401). The newest copy wins.
    NSData *kc = (__bridge NSData *)out, *bk2 = [NSData dataWithContentsOfFile:BackupPath(account, service)];
    if ([bk2 length] && ![bk2 isEqualToData:kc]) {
      NSData *keep = bk2; CFRelease(out);
      SecItemDelete((__bridge CFDictionaryRef)[self queryForAccount:account service:service]);
      [self setData:keep account:account service:service error:NULL];
      return keep;
    }
    if (![bk2 length]) [kc writeToFile:BackupPath(account, service) options:NSDataWritingAtomic error:NULL];
  }
  if (st != errSecSuccess || !out) {
    if (out) CFRelease(out);
    NSData *bk = [NSData dataWithContentsOfFile:BackupPath(account, service)];            // Keychain lost or unreadable: use the backup copy
    if (bk) {
      if (st == errSecItemNotFound) [self setData:bk account:account service:service error:NULL];        // the Keychain really lost it: put it back once
      else CachePut(account, service, bk);                                                               // refused (missing entitlement, locked): the file copy is the login, do not ask again
      return bk;
    }
    if (st == errSecItemNotFound) return nil;
    if (error) *error = KCError(st, @"SecItemCopyMatching");
    return nil;
  }
  NSData *good = (__bridge_transfer NSData *)out;
  CachePut(account, service, good);
  return good;
}

static NSString *ShortPrint(NSData *d) {
  if (![d length]) return @"-";
  unsigned char h[CC_SHA256_DIGEST_LENGTH]; CC_SHA256([d bytes], (CC_LONG)[d length], h);
  return [NSString stringWithFormat:@"%02x%02x%02x%02x", h[0], h[1], h[2], h[3]];
}
+ (NSString *)describeAccount:(NSString *)account service:(NSString *)service {
  NSMutableDictionary *q = [self queryForAccount:account service:service];
  [q setObject:(__bridge id)kCFBooleanTrue forKey:(__bridge id)kSecReturnData];
  [q setObject:(__bridge id)kSecMatchLimitOne forKey:(__bridge id)kSecMatchLimit];
  CFTypeRef out = NULL; OSStatus st = SecItemCopyMatching((__bridge CFDictionaryRef)q, &out);
  NSData *kc = (st == errSecSuccess && out) ? (__bridge_transfer NSData *)out : nil;
  NSData *bk = [NSData dataWithContentsOfFile:BackupPath(account, service)];
  return [NSString stringWithFormat:@"Keychain %lu byte (%@, stato %d), file %lu byte (%@), %@", (unsigned long)[kc length], ShortPrint(kc), (int)st, (unsigned long)[bk length], ShortPrint(bk), ([kc length] && [bk length]) ? ([kc isEqualToData:bk] ? @"uguali" : @"DIVERSI") : @"uno dei due manca"];
}

+ (BOOL)removeAccount:(NSString *)account service:(NSString *)service error:(NSError **)error {
  CachePut(account, service, nil);
  [[NSFileManager defaultManager] removeItemAtPath:BackupPath(account, service) error:NULL];
  OSStatus st = SecItemDelete((__bridge CFDictionaryRef)[self queryForAccount:account service:service]);
  if (st != errSecSuccess && st != errSecItemNotFound) {
    if (error) *error = KCError(st, @"SecItemDelete");
    return NO;
  }
  return YES;
}
@end
