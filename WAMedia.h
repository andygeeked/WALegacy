// Copyright (c) 2026 AndyOldTech (andygeeked). All Rights Reserved.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
// Photos kept in memory for the chat bubbles: smaller on 512 MB devices (iPad mini 1, iPhone 4/4S) so iOS does not kill the app.
// Cache size that follows the device: devices with less than 700 MB of RAM (iPhone 4/4S, iPad 2, iPad mini) keep fewer pictures in memory, so iOS has no reason to kill the app.
static inline NSUInteger WACacheLimit(NSUInteger normal, NSUInteger low) { return [[NSProcessInfo processInfo] physicalMemory] < 700ULL * 1024 * 1024 ? low : normal; }
static inline int WAPhotoSide(void) { return [[NSProcessInfo processInfo] physicalMemory] < 700ULL * 1024 * 1024 ? 640 : 1024; }

// WhatsApp media crypto + CDN transfer (images, voice notes).
// File = AES-256-CBC(plain) || HMAC-SHA256(macKey, iv||cipher)[0:10]; keys = HKDF(mediaKey, "WhatsApp <Type> Keys", 112 bytes).
@interface WAMedia : NSObject
+ (NSString *)hkdfInfoForKind:(NSString *)kind;                  // @"image" / @"audio" / @"video" / @"document"
+ (NSData *)decrypt:(NSData *)file mediaKey:(NSData *)key kind:(NSString *)kind error:(NSString **)err;
+ (NSData *)encrypt:(NSData *)plain mediaKey:(NSData *)key kind:(NSString *)kind;   // cipher || mac10
+ (NSData *)sha256:(NSData *)d;
// Downloads and decrypts. media: url, directPath, mediaKey, kind, fileEncSha256 (optional). Completion runs on the MAIN queue.
+ (void)download:(NSDictionary *)media completion:(void (^)(NSData *plain, NSString *err))done;
// Blocking (call from a background queue). Returns @{url, directPath} or nil with *err.
+ (NSDictionary *)upload:(NSData *)encrypted kind:(NSString *)kind encSha:(NSData *)encSha host:(NSString *)host auth:(NSString *)auth error:(NSString **)err;
// Video frames with the right shape: the box of a video bubble must have the proportions the video is shown with (phones record portrait clips as rotated landscape
// ones, and on old iOS versions AVAssetImageGenerator then returns a frame with the wrong size or margins when a maximum size is set).
+ (CGSize)videoDisplaySizeForAsset:(AVAsset *)as;                                  // size the video is played at (transform applied); zero if no video track
+ (AVAssetImageGenerator *)videoGeneratorForAsset:(AVAsset *)as maxSide:(CGFloat)ms;
+ (UIImage *)videoFrameWith:(AVAssetImageGenerator *)g display:(CGSize)ds at:(CMTime)t maxSide:(CGFloat)ms;   // nil on failure; longest side is at most ms
+ (UIImage *)videoPosterAtPath:(NSString *)path time:(double)secs maxSide:(CGFloat)ms;
+ (NSData *)opusFromWav:(NSData *)wav;      // WAV recording -> Ogg/Opus voice note (nil on failure)
+ (NSData *)wavFromOgg:(NSData *)ogg;        // Ogg/Opus voice note -> 16 kHz WAV playable by AVAudioPlayer (nil on failure)
// Decodes a WebP (sticker) to PNG data, scaled so the longest side is at most maxSide. nil on failure.
+ (NSData *)pngFromWebP:(NSData *)webp maxSide:(int)maxSide;
// Memory-safe decode: ImageIO thumbnail (orientation applied) with longest side <= maxSide. nil on failure.
+ (UIImage *)scaledImageWithData:(NSData *)d maxSide:(int)maxSide;
+ (UIImage *)scaledImageAtPath:(NSString *)path maxSide:(int)maxSide;
// Animated WebP sticker -> animated UIImage (frames <= maxSide). nil if the file is not animated.
+ (UIImage *)animatedImageFromWebP:(NSData *)webp maxSide:(int)maxSide;
@end

// Document download that can be paused, resumed (HTTP Range) and cancelled. Callbacks run on the main queue; err == @"__cancelled" after -cancel.
@interface WADocDownload : NSObject
@property (nonatomic, readonly) BOOL paused;
@property (nonatomic, readonly) NSUInteger received, expected;
- (id)initWithMedia:(NSDictionary *)media expected:(NSUInteger)expected progress:(void (^)(NSUInteger got, NSUInteger total))progress completion:(void (^)(NSData *plain, NSString *err))done;
- (void)start;
- (void)pause;
- (void)resume;
- (void)cancel;
@end
