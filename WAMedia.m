// Copyright (c) 2026 AndyOldTech (andygeeked). All Rights Reserved.
#import "WAMedia.h"
#import "WANoise.h"
#import "WACryptoCore.h"
#import <Security/Security.h>
#import "WAOpus.h"
#import "WAWebP.h"
#import <ImageIO/ImageIO.h>
#import <UIKit/UIKit.h>
#import <CoreGraphics/CoreGraphics.h>

// Old iOS versions miss newer root certificates, so downloads/uploads from the WhatsApp media servers fail with "a secure connection cannot be established".
// Only when the system refuses the certificate (the challenge is raised only then) and only for WhatsApp hosts the connection is still allowed: the media files are end-to-end
// encrypted and checked with a MAC, so a forged server cannot read or alter them.
static BOOL WATrustedHost(NSString *h) { h = [h lowercaseString]; return [h hasSuffix:@".whatsapp.net"] || [h hasSuffix:@".whatsapp.com"] || [h hasSuffix:@".fbcdn.net"]; }
static void WAAnswerTrust(NSURLAuthenticationChallenge *ch) {
  NSURLProtectionSpace *ps = [ch protectionSpace];
  if ([[ps authenticationMethod] isEqualToString:NSURLAuthenticationMethodServerTrust] && WATrustedHost([ps host]) && [ps serverTrust])
    [[ch sender] useCredential:[NSURLCredential credentialForTrust:[ps serverTrust]] forAuthenticationChallenge:ch];
  else [[ch sender] continueWithoutCredentialForAuthenticationChallenge:ch];
}
@interface WATrustConn : NSObject { NSMutableData *_data; NSHTTPURLResponse *_resp; NSError *_err; volatile BOOL _done; }
+ (NSData *)fetch:(NSURLRequest *)rq response:(NSHTTPURLResponse **)resp error:(NSError **)err;
@end
@implementation WATrustConn
// Normal request first. Only when the old trust store rejects the certificate (SSL error) the request is repeated with a connection
// that accepts WhatsApp's own hosts. The waiting is a plain sleep (no run loop), so it never keeps the CPU busy.
+ (NSData *)fetch:(NSURLRequest *)rq response:(NSHTTPURLResponse **)resp error:(NSError **)err {
  NSURLResponse *r0 = nil; NSError *e0 = nil;
  NSData *d0 = [NSURLConnection sendSynchronousRequest:rq returningResponse:&r0 error:&e0];
  if (d0 && !e0) { if (resp) *resp = [r0 isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *)r0 : nil; if (err) *err = nil; return d0; }
  BOOL ssl = e0 && [[e0 domain] isEqualToString:NSURLErrorDomain] && (([e0 code] <= -1200 && [e0 code] >= -1206) || [e0 code] == -2000);
  if (!ssl) { if (resp) *resp = nil; if (err) *err = e0; return nil; }
  WATrustConn *t = [[WATrustConn alloc] init]; t->_data = [NSMutableData data];
  NSURLConnection *c = [[NSURLConnection alloc] initWithRequest:rq delegate:t startImmediately:NO];
  NSOperationQueue *oq = [[NSOperationQueue alloc] init]; [oq setMaxConcurrentOperationCount:1]; [c setDelegateQueue:oq]; [c start];
  NSDate *dead = [NSDate dateWithTimeIntervalSinceNow:[rq timeoutInterval] > 0 ? [rq timeoutInterval] * 2 : 120];
  while (!t->_done && [dead timeIntervalSinceNow] > 0) [NSThread sleepForTimeInterval:0.05];
  if (!t->_done) { [c cancel]; t->_err = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorTimedOut userInfo:nil]; t->_done = YES; }
  [oq cancelAllOperations];
  if (resp) *resp = t->_resp; if (err) *err = t->_err;
  return t->_err ? nil : t->_data;
}
- (void)connection:(NSURLConnection *)c didReceiveAuthenticationChallenge:(NSURLAuthenticationChallenge *)ch { WAAnswerTrust(ch); }
- (void)connection:(NSURLConnection *)c willSendRequestForAuthenticationChallenge:(NSURLAuthenticationChallenge *)ch { WAAnswerTrust(ch); }
- (void)connection:(NSURLConnection *)c didReceiveResponse:(NSURLResponse *)r { _resp = [r isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *)r : nil; [_data setLength:0]; }
- (void)connection:(NSURLConnection *)c didReceiveData:(NSData *)d { if (!_done) [_data appendData:d]; }
- (void)connection:(NSURLConnection *)c didFailWithError:(NSError *)e { _err = e; _done = YES; }
- (void)connectionDidFinishLoading:(NSURLConnection *)c { _done = YES; }
@end

@implementation WAMedia

+ (CGSize)videoDisplaySizeForAsset:(AVAsset *)as {
  NSArray *vt = [as tracksWithMediaType:AVMediaTypeVideo]; if (![vt count]) return CGSizeZero;
  AVAssetTrack *t = [vt objectAtIndex:0];
  CGSize d = CGSizeApplyAffineTransform(t.naturalSize, t.preferredTransform);
  return CGSizeMake(fabs(d.width), fabs(d.height));
}
+ (AVAssetImageGenerator *)videoGeneratorForAsset:(AVAsset *)as maxSide:(CGFloat)ms {
  AVAssetImageGenerator *g = [[AVAssetImageGenerator alloc] initWithAsset:as];
  g.appliesPreferredTrackTransform = YES;
  NSArray *vt = [as tracksWithMediaType:AVMediaTypeVideo];
  if ([vt count] && ms > 1) {
    CGAffineTransform tf = ((AVAssetTrack *)[vt objectAtIndex:0]).preferredTransform;
    if (tf.b == 0 && tf.c == 0 && tf.a > 0 && tf.d > 0) g.maximumSize = CGSizeMake(ms, ms);      // a maximum size is only safe for clips that are not rotated
  }
  return g;
}
+ (UIImage *)videoFrameWith:(AVAssetImageGenerator *)g display:(CGSize)ds at:(CMTime)t maxSide:(CGFloat)ms {
  CGImageRef ref = [g copyCGImageAtTime:t actualTime:NULL error:NULL];
  if (!ref) return nil;
  CGFloat iw = CGImageGetWidth(ref), ih = CGImageGetHeight(ref);
  if (ds.width < 2 || ds.height < 2) ds = CGSizeMake(iw, ih);
  UIImage *src = [UIImage imageWithCGImage:ref];
  if ((ds.height > ds.width) != (ih > iw) && fabs(iw - ih) > 2) src = [UIImage imageWithCGImage:ref scale:1 orientation:UIImageOrientationRight];      // came out turned: stand it up
  CGImageRelease(ref);
  CGFloat k = MIN(1.0, ms / MAX(ds.width, ds.height));
  CGSize out = CGSizeMake(MAX(2, floorf(ds.width * k)), MAX(2, floorf(ds.height * k)));
  CGFloat f = MAX(out.width / src.size.width, out.height / src.size.height);             // fill the box in the video's own proportions, no margins
  UIGraphicsBeginImageContextWithOptions(out, YES, 1);
  [src drawInRect:CGRectMake((out.width - src.size.width * f) / 2, (out.height - src.size.height * f) / 2, src.size.width * f, src.size.height * f)];
  UIImage *r = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  return r;
}
+ (UIImage *)videoPosterAtPath:(NSString *)path time:(double)secs maxSide:(CGFloat)ms {
  if (![path length]) return nil;
  UIImage *r = nil;
  @autoreleasepool {
    AVURLAsset *as = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:path] options:nil];
    r = [self videoFrameWith:[self videoGeneratorForAsset:as maxSide:ms] display:[self videoDisplaySizeForAsset:as] at:CMTimeMakeWithSeconds(secs, 600) maxSide:ms];
  }
  return r;
}

+ (NSString *)hkdfInfoForKind:(NSString *)kind {
  if ([kind isEqualToString:@"image"]) return @"WhatsApp Image Keys";
  if ([kind isEqualToString:@"audio"]) return @"WhatsApp Audio Keys";
  if ([kind isEqualToString:@"video"]) return @"WhatsApp Video Keys";
  if ([kind isEqualToString:@"history"]) return @"WhatsApp History Keys";
  return @"WhatsApp Document Keys";
}

+ (NSData *)opusFromWav:(NSData *)wav {
  int16_t *pcm = NULL; size_t n = 0;
  if (!wav || wa_wav_to_pcm16k([wav bytes], [wav length], &pcm, &n) != 0) return nil;
  uint8_t *o = NULL; size_t ol = 0; NSData *r = nil;
  if (wa_opus_pcm_to_ogg(pcm, n, &o, &ol) == 0) { r = [NSData dataWithBytes:o length:ol]; free(o); }
  free(pcm); return r;
}
+ (NSData *)wavFromOgg:(NSData *)ogg {
  int16_t *pcm = NULL; size_t n = 0;
  if (!ogg || wa_opus_ogg_to_pcm([ogg bytes], [ogg length], &pcm, &n) != 0) return nil;
  uint8_t *w = NULL; size_t wl = 0; NSData *r = nil;
  if (wa_pcm16k_to_wav(pcm, n, &w, &wl) == 0) { r = [NSData dataWithBytes:w length:wl]; free(w); }
  free(pcm); return r;
}
+ (NSData *)sha256:(NSData *)d { uint8_t h[32]; wa_n_sha256([d bytes], [d length], h); return [NSData dataWithBytes:h length:32]; }

static NSData *Expand(NSData *mediaKey, NSString *info) {
  NSMutableData *o = [NSMutableData dataWithLength:112]; uint8_t zero[32]; memset(zero, 0, 32);
  const char *ci = [info UTF8String];
  if (wa_n_hkdf([mediaKey bytes], [mediaKey length], zero, 32, (const uint8_t *)ci, strlen(ci), [o mutableBytes], 112) != 0) return nil;
  return o;
}

+ (NSData *)decrypt:(NSData *)file mediaKey:(NSData *)key kind:(NSString *)kind error:(NSString **)err {
  __autoreleasing NSString *dummy = nil; if (!err) err = &dummy;
  if ([key length] != 32) { *err = @"mediaKey non valida"; return nil; }
  if ([file length] < 26) { *err = @"file troppo corto"; return nil; }
  NSData *k = Expand(key, [self hkdfInfoForKind:kind]); if (!k) { *err = @"HKDF fallito"; return nil; }
  const uint8_t *kb = [k bytes]; const uint8_t *iv = kb, *ck = kb + 16, *mk = kb + 48;
  NSUInteger clen = [file length] - 10;
  NSMutableData *macIn = [NSMutableData dataWithBytes:iv length:16]; [macIn appendBytes:[file bytes] length:clen];
  uint8_t mac[32]; wa_n_hmac_sha256(mk, 32, [macIn bytes], [macIn length], mac);
  if (!wa_ct_equal(mac, (const uint8_t *)[file bytes] + clen, 10)) { *err = @"MAC del media non valido (chiave o file errati)"; return nil; }
  NSMutableData *pt = [NSMutableData dataWithLength:clen + 16]; size_t plen = 0;
  if (wa_aes256cbc_decrypt(ck, iv, [file bytes], clen, [pt mutableBytes], [pt length], &plen) != WA_CRYPTO_OK) { *err = @"AES-CBC del media fallito"; return nil; }
  [pt setLength:plen];
  return pt;
}

+ (NSData *)encrypt:(NSData *)plain mediaKey:(NSData *)key kind:(NSString *)kind {
  NSData *k = Expand(key, [self hkdfInfoForKind:kind]); if (!k) return nil;
  const uint8_t *kb = [k bytes]; const uint8_t *iv = kb, *ck = kb + 16, *mk = kb + 48;
  NSMutableData *ct = [NSMutableData dataWithLength:[plain length] + 32]; size_t clen = 0;
  if (wa_aes256cbc_encrypt(ck, iv, [plain bytes], [plain length], [ct mutableBytes], [ct length], &clen) != WA_CRYPTO_OK) return nil;
  [ct setLength:clen];
  NSMutableData *macIn = [NSMutableData dataWithBytes:iv length:16]; [macIn appendData:ct];
  uint8_t mac[32]; wa_n_hmac_sha256(mk, 32, [macIn bytes], [macIn length], mac);
  [ct appendBytes:mac length:10];
  return ct;
}

+ (void)download:(NSDictionary *)media completion:(void (^)(NSData *, NSString *))done {
  dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
    NSString *url = [media objectForKey:@"url"], *dp = [media objectForKey:@"directPath"];
    NSMutableArray *cands = [NSMutableArray array];
    if ([url length]) [cands addObject:url];
    if ([dp length]) { NSString *fb = [@"https://mmg.whatsapp.net" stringByAppendingString:dp]; if (![cands containsObject:fb]) [cands addObject:fb]; }     // the url host may not resolve: fall back to the main media host
    NSString *err = nil; NSData *plain = nil;
    if (![cands count]) err = @"nessun indirizzo di download";
    NSUInteger ci;
    for (ci = 0; ci < [cands count] && !plain; ci++) {
      NSString *cu = [cands objectAtIndex:ci]; err = nil;
      NSMutableURLRequest *rq = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:cu] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:60];
      [rq setValue:@"https://web.whatsapp.com" forHTTPHeaderField:@"Origin"];
      NSHTTPURLResponse *resp = nil; NSError *ne = nil;
      NSData *enc = [WATrustConn fetch:rq response:&resp error:&ne];
      if (!enc) err = [NSString stringWithFormat:@"download fallito (%@): %@", [[NSURL URLWithString:cu] host], [ne localizedDescription] ? [ne localizedDescription] : @"rete"];
      else if ([resp statusCode] != 200) err = [NSString stringWithFormat:@"download: HTTP %ld", (long)[resp statusCode]];
      else {
        NSString *e2 = nil;
        plain = [self decrypt:enc mediaKey:[media objectForKey:@"mediaKey"] kind:[media objectForKey:@"kind"] error:&e2];
        if (!plain) err = e2;
      }
    }
    dispatch_async(dispatch_get_main_queue(), ^{ done(plain, err); });
  });
}

static NSString *B64URL(NSData *d) {
  char b[128]; size_t n = wa_base64_encode([d bytes], [d length], b); NSMutableString *s = [NSMutableString stringWithCapacity:n]; size_t i;
  for (i = 0; i < n; i++) { char c = b[i]; if (c == '=') continue; if (c == '+') c = '-'; else if (c == '/') c = '_'; [s appendFormat:@"%c", c]; }
  return s;
}

+ (NSDictionary *)upload:(NSData *)enc kind:(NSString *)kind encSha:(NSData *)encSha host:(NSString *)host auth:(NSString *)auth error:(NSString **)err {
  __autoreleasing NSString *dummy = nil; if (!err) err = &dummy;
  NSString *tok = B64URL(encSha), *seg = [kind isEqualToString:@"audio"] ? @"audio" : ([kind isEqualToString:@"video"] ? @"video" : ([kind isEqualToString:@"document"] ? @"document" : @"image"));
  NSString *au = (__bridge_transfer NSString *)CFURLCreateStringByAddingPercentEscapes(NULL, (__bridge CFStringRef)auth, NULL, CFSTR("!*'();:@&=+$,/?%#[]"), kCFStringEncodingUTF8);
  NSString *u = [NSString stringWithFormat:@"https://%@/mms/%@/%@?auth=%@&token=%@", host, seg, tok, au ? au : auth, tok];
  NSMutableURLRequest *rq = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:u] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:120];
  [rq setHTTPMethod:@"POST"]; [rq setHTTPBody:enc];
  [rq setValue:@"application/octet-stream" forHTTPHeaderField:@"Content-Type"];
  [rq setValue:@"https://web.whatsapp.com" forHTTPHeaderField:@"Origin"];
  NSHTTPURLResponse *resp = nil; NSError *ne = nil;
  NSData *body = [WATrustConn fetch:rq response:&resp error:&ne];
  if (!body) { *err = [NSString stringWithFormat:@"upload fallito: %@", [ne localizedDescription] ? [ne localizedDescription] : @"rete"]; return nil; }
  if ([resp statusCode] != 200) { *err = [NSString stringWithFormat:@"upload: HTTP %ld", (long)[resp statusCode]]; return nil; }
  id j = [NSJSONSerialization JSONObjectWithData:body options:0 error:NULL];
  if (![j isKindOfClass:[NSDictionary class]] || ![[j objectForKey:@"url"] length]) { *err = @"upload: risposta del server non valida"; return nil; }
  return [NSDictionary dictionaryWithObjectsAndKeys:[j objectForKey:@"url"], @"url", ([j objectForKey:@"direct_path"] ? [j objectForKey:@"direct_path"] : @""), @"directPath", nil];
}
+ (NSData *)pngFromWebP:(NSData *)webp maxSide:(int)maxSide {
  int w = 0, h = 0; uint8_t *px = NULL;
  if (!WAWebPDecode((const uint8_t *)[webp bytes], [webp length], &w, &h, &px) || !px) return nil;
  size_t n = (size_t)w * h, k;
  for (k = 0; k < n; k++) { uint8_t *p = px + k * 4; uint32_t a = p[3]; if (a < 255) { p[0] = (uint8_t)((p[0] * a + 127) / 255); p[1] = (uint8_t)((p[1] * a + 127) / 255); p[2] = (uint8_t)((p[2] * a + 127) / 255); } }   // premultiply for CoreGraphics
  CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
  CGContextRef c = CGBitmapContextCreate(px, w, h, 8, (size_t)w * 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
  CGImageRef cg = c ? CGBitmapContextCreateImage(c) : NULL;
  NSData *out = nil;
  if (cg) {
    UIImage *img = [UIImage imageWithCGImage:cg];
    CGFloat sc = (CGFloat)maxSide / (CGFloat)MAX(w, h);
    if (sc < 1) {
      CGSize d = CGSizeMake(floorf(w * sc), floorf(h * sc));
      UIGraphicsBeginImageContextWithOptions(d, NO, 1);
      [img drawInRect:CGRectMake(0, 0, d.width, d.height)];
      img = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
    }
    out = UIImagePNGRepresentation(img);
    CGImageRelease(cg);
  }
  if (c) CGContextRelease(c);
  CGColorSpaceRelease(cs); free(px);
  return out;
}

static void AnimFrameCB(void *ctx, const uint8_t *rgba, int w, int h, int dur) {
  NSMutableDictionary *st = (__bridge NSMutableDictionary *)ctx;
  size_t n = (size_t)w * h, k; uint8_t *px = (uint8_t *)malloc(n * 4); if (!px) return;
  for (k = 0; k < n; k++) { uint32_t a = rgba[k * 4 + 3]; px[k * 4] = (uint8_t)((rgba[k * 4] * a + 127) / 255); px[k * 4 + 1] = (uint8_t)((rgba[k * 4 + 1] * a + 127) / 255); px[k * 4 + 2] = (uint8_t)((rgba[k * 4 + 2] * a + 127) / 255); px[k * 4 + 3] = (uint8_t)a; }
  CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
  CGContextRef c = CGBitmapContextCreate(px, w, h, 8, (size_t)w * 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
  CGImageRef cg = c ? CGBitmapContextCreateImage(c) : NULL;
  if (cg) {
    UIImage *u = [UIImage imageWithCGImage:cg]; CGImageRelease(cg);
    [[st objectForKey:@"frames"] addObject:u];
    [st setObject:[NSNumber numberWithInt:[[st objectForKey:@"ms"] intValue] + dur] forKey:@"ms"];
  }
  if (c) CGContextRelease(c);
  CGColorSpaceRelease(cs); free(px);
}
+ (UIImage *)animatedImageFromWebP:(NSData *)webp maxSide:(int)maxSide {
  if ([webp length] < 30) return nil;
  NSMutableDictionary *st = [NSMutableDictionary dictionaryWithObjectsAndKeys:[NSMutableArray array], @"frames", [NSNumber numberWithInt:0], @"ms", nil];
  int n = WAWebPAnimate((const uint8_t *)[webp bytes], [webp length], maxSide, 48, AnimFrameCB, (__bridge void *)st);
  NSArray *fr = [st objectForKey:@"frames"];
  if (n < 2 || [fr count] < 2) return nil;
  return [UIImage animatedImageWithImages:fr duration:[[st objectForKey:@"ms"] intValue] / 1000.0];
}

static UIImage *ThumbFromSource(CGImageSourceRef src, int maxSide) {
  if (!src) return nil;
  NSDictionary *o = [NSDictionary dictionaryWithObjectsAndKeys:(id)kCFBooleanTrue, (id)kCGImageSourceCreateThumbnailFromImageAlways, (id)kCFBooleanTrue, (id)kCGImageSourceCreateThumbnailWithTransform, (id)kCFBooleanTrue, (id)kCGImageSourceShouldCache, [NSNumber numberWithInt:maxSide], (id)kCGImageSourceThumbnailMaxPixelSize, nil];
  CGImageRef cg = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)o);
  CFRelease(src);
  if (!cg) return nil;
  UIImage *u = [UIImage imageWithCGImage:cg]; CGImageRelease(cg); return u;
}
+ (UIImage *)scaledImageWithData:(NSData *)d maxSide:(int)maxSide {
  if (![d length]) return nil;
  UIImage *u = ThumbFromSource(CGImageSourceCreateWithData((__bridge CFDataRef)d, NULL), maxSide);
  return u ? u : [UIImage imageWithData:d];
}
+ (UIImage *)scaledImageAtPath:(NSString *)path maxSide:(int)maxSide {
  if (![path length]) return nil;
  UIImage *u = ThumbFromSource(CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], NULL), maxSide);
  return u ? u : [UIImage imageWithContentsOfFile:path];
}
@end


@implementation WADocDownload {
  NSDictionary *_media; NSMutableArray *_cands; NSUInteger _ci;
  NSMutableData *_buf; NSURLConnection *_conn;
  void (^_progress)(NSUInteger, NSUInteger); void (^_done)(NSData *, NSString *);
  BOOL _paused, _finished; NSUInteger _expected; int _status;
}
@synthesize paused = _paused;
- (NSUInteger)received { return [_buf length]; }
- (NSUInteger)expected { return _expected; }
- (id)initWithMedia:(NSDictionary *)media expected:(NSUInteger)expected progress:(void (^)(NSUInteger, NSUInteger))progress completion:(void (^)(NSData *, NSString *))done {
  self = [super init];
  if (self) {
    _media = media; _expected = expected; _progress = [progress copy]; _done = [done copy]; _buf = [NSMutableData data];
    _cands = [NSMutableArray array];
    NSString *url = [media objectForKey:@"url"], *dp = [media objectForKey:@"directPath"];
    if ([url length]) [_cands addObject:url];
    if ([dp length]) { NSString *fb = [@"https://mmg.whatsapp.net" stringByAppendingString:dp]; if (![_cands containsObject:fb]) [_cands addObject:fb]; }
  }
  return self;
}
- (void)finishWith:(NSData *)plain error:(NSString *)err {
  if (_finished) return; _finished = YES;
  void (^d)(NSData *, NSString *) = _done; _done = nil; _progress = nil;
  if (d) d(plain, err);
}
- (void)open {
  if (_finished) return;
  if (_ci >= [_cands count]) { [self finishWith:nil error:@"nessun indirizzo di download"]; return; }
  NSMutableURLRequest *rq = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[_cands objectAtIndex:_ci]] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:60];
  [rq setValue:@"https://web.whatsapp.com" forHTTPHeaderField:@"Origin"];
  if ([_buf length] > 0) [rq setValue:[NSString stringWithFormat:@"bytes=%lu-", (unsigned long)[_buf length]] forHTTPHeaderField:@"Range"];
  _conn = [[NSURLConnection alloc] initWithRequest:rq delegate:self startImmediately:NO];
  [_conn scheduleInRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
  [_conn start];
}
- (void)start { _paused = NO; [self open]; }
- (void)pause { if (_finished || _paused) return; _paused = YES; [_conn cancel]; _conn = nil; }
- (void)resume { if (_finished || !_paused) return; _paused = NO; [self open]; }
- (void)cancel { if (_finished) return; [_conn cancel]; _conn = nil; _buf = nil; [self finishWith:nil error:@"__cancelled"]; }
- (void)tryNextOr:(NSString *)err {
  _conn = nil;
  if (_ci + 1 < [_cands count]) { _ci++; _buf = [NSMutableData data]; [self open]; return; }
  [self finishWith:nil error:err];
}
- (void)connection:(NSURLConnection *)c didReceiveResponse:(NSURLResponse *)r {
  if (c != _conn) return;
  NSHTTPURLResponse *h = (NSHTTPURLResponse *)r; _status = (int)[h statusCode];
  if (_status == 200) { [_buf setLength:0]; if ([h expectedContentLength] > 0) _expected = (NSUInteger)[h expectedContentLength]; }
  else if (_status == 206) { NSUInteger cl = (NSUInteger)[h expectedContentLength]; if ([h expectedContentLength] > 0) _expected = [_buf length] + cl; }
  else { [_conn cancel]; [self tryNextOr:[NSString stringWithFormat:@"download: HTTP %d", _status]]; }
}
- (void)connection:(NSURLConnection *)c didReceiveData:(NSData *)d {
  if (c != _conn || (_status != 200 && _status != 206)) return;
  [_buf appendData:d]; if (_progress) _progress([_buf length], _expected);
}
- (void)connection:(NSURLConnection *)c didReceiveAuthenticationChallenge:(NSURLAuthenticationChallenge *)ch { WAAnswerTrust(ch); }
- (void)connection:(NSURLConnection *)c willSendRequestForAuthenticationChallenge:(NSURLAuthenticationChallenge *)ch { WAAnswerTrust(ch); }
- (void)connection:(NSURLConnection *)c didFailWithError:(NSError *)e {
  if (c != _conn) return;
  [self tryNextOr:[NSString stringWithFormat:@"download fallito: %@", [e localizedDescription] ? [e localizedDescription] : @"rete"]];
}
- (void)connectionDidFinishLoading:(NSURLConnection *)c {
  if (c != _conn) return;
  _conn = nil; NSData *enc = _buf; _buf = nil;
  dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
    NSString *e2 = nil; NSData *plain = [WAMedia decrypt:enc mediaKey:[_media objectForKey:@"mediaKey"] kind:[_media objectForKey:@"kind"] error:&e2];
    dispatch_async(dispatch_get_main_queue(), ^{ [self finishWith:plain error:(plain ? nil : (e2 ? e2 : @"decifratura fallita"))]; });
  });
}
@end
