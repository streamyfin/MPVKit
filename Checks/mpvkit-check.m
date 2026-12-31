// Checks a built MPVKit.xcframework from inside a simulator, without an app.
//
//   mpvkit-check licence
//   mpvkit-check features <file>            one "<kind> <name>" per line (decoder, demuxer, filter)
//   mpvkit-check play <url> [name=value...] plays to the end with no output
//   mpvkit-check session <url>              plays on ao_audiounit in a session the host configured
//   mpvkit-check overlay <url> <subtitles> [name=value...]
//                                           subtitles composited into the frames of vo_avfoundation
//
// Prints one line per check and exits 1 when one of them fails.
#import <AVFAudio/AVFAudio.h>
#import <AVFoundation/AVFoundation.h>
#import <Foundation/Foundation.h>
#include <MPVKit/MPVKit.h>

// The framework ships mpv's headers only; these come from the FFmpeg linked into it.
extern const char *avcodec_license(void);
extern const void *avcodec_find_decoder_by_name(const char *name);
extern const void *av_find_input_format(const char *name);
extern const void *avfilter_get_by_name(const char *name);

static int failures = 0;

static void report(BOOL ok, NSString *line) {
    printf("%s %s\n", ok ? "ok  " : "FAIL", line.UTF8String);
    if (!ok) failures++;
}

static void checkLicence(void) {
    NSString *licence = @(avcodec_license());
    report([licence hasPrefix:@"LGPL version 3"], [@"licence: " stringByAppendingString:licence]);
}

static void checkFeatures(const char *path) {
    NSString *list = [NSString stringWithContentsOfFile:@(path) encoding:NSUTF8StringEncoding error:nil];
    report(list.length > 0, @"features: list read");
    for (NSString *line in [list componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]) {
        NSArray<NSString *> *parts = [line componentsSeparatedByString:@" "];
        if (parts.count != 2 || [line hasPrefix:@"#"]) continue;
        const char *name = parts[1].UTF8String;
        BOOL found = [parts[0] isEqual:@"decoder"] ? avcodec_find_decoder_by_name(name) != NULL
                   : [parts[0] isEqual:@"demuxer"] ? av_find_input_format(name) != NULL
                   : [parts[0] isEqual:@"filter"] && avfilter_get_by_name(name) != NULL;
        report(found, line);
    }
}

/// Plays `url` until it ends. `onPlaying` runs once, when the first output is up.
static void play(const char *url, NSDictionary<NSString *, NSString *> *options, void (^onPlaying)(mpv_handle *)) {
    mpv_handle *mpv = mpv_create();
    mpv_set_option_string(mpv, "config", "no");
    mpv_set_option_string(mpv, "vo", "null");
    for (NSString *name in options) {
        int status = mpv_set_option_string(mpv, name.UTF8String, options[name].UTF8String);
        if (status < 0) report(NO, [NSString stringWithFormat:@"option %@: %s", name, mpv_error_string(status)]);
    }
    mpv_request_log_messages(mpv, "warn");
    mpv_initialize(mpv);
    const char *load[] = {"loadfile", url, NULL};
    mpv_command(mpv, load);
    NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:120];
    NSString *end = @"timed out";
    while (limit.timeIntervalSinceNow > 0) {
        mpv_event *event = mpv_wait_event(mpv, 1);
        if (event->event_id == MPV_EVENT_LOG_MESSAGE) {
            mpv_event_log_message *m = event->data;
            fprintf(stderr, "[%s] %s", m->prefix, m->text);
        } else if (event->event_id == MPV_EVENT_PLAYBACK_RESTART && onPlaying) {
            onPlaying(mpv);
            onPlaying = nil;
        } else if (event->event_id == MPV_EVENT_END_FILE) {
            mpv_event_end_file *e = event->data;
            end = e->reason == MPV_END_FILE_REASON_EOF ? @"eof" : @(mpv_error_string(e->error));
            break;
        }
    }
    char *version = mpv_get_property_string(mpv, "mpv-version");
    report([end isEqual:@"eof"], [NSString stringWithFormat:@"play: %@ (%s)", end, version ?: "?"]);
    mpv_free(version);
    mpv_terminate_destroy(mpv);
}

static void checkSession(const char *url) {
    AVAudioSession *session = AVAudioSession.sharedInstance;
    [session setCategory:AVAudioSessionCategoryPlayback mode:AVAudioSessionModeDefault
        routeSharingPolicy:AVAudioSessionRouteSharingPolicyLongFormAudio options:0 error:nil];
    [session setActive:YES error:nil];
    play(url, @{@"ao" : @"audiounit", @"vid" : @"no"}, ^(mpv_handle *mpv) {
        char *ao = mpv_get_property_string(mpv, "current-ao");
        report(ao && !strcmp(ao, "audiounit"), [NSString stringWithFormat:@"session: output %s", ao ?: "none"]);
        mpv_free(ao);
        report(session.routeSharingPolicy == AVAudioSessionRouteSharingPolicyLongFormAudio,
               [NSString stringWithFormat:@"session: policy %ld while playing (1 is longFormAudio)", (long)session.routeSharingPolicy]);
        report([session.mode isEqual:AVAudioSessionModeDefault], [@"session: mode " stringByAppendingString:session.mode]);
    });
}

/// The layer handed to mpv: keeps the last frame it was given instead of showing it.
@interface CaptureLayer : AVSampleBufferDisplayLayer
@end
static CVPixelBufferRef lastFrame;
static int frameCount;

@implementation CaptureLayer
- (void)enqueueSampleBuffer:(CMSampleBufferRef)sample {
    @synchronized(CaptureLayer.class) {
        CVPixelBufferRelease(lastFrame);
        lastFrame = CVPixelBufferRetain(CMSampleBufferGetImageBuffer(sample));
        frameCount++;
    }
}
@end

/// Runs mpv's events until a frame newer than number `*seen` arrives, and sets `*seen` to its number. NULL when none does in `seconds`.
static CVPixelBufferRef nextFrameWithin(mpv_handle *mpv, int *seen, double seconds) CF_RETURNS_RETAINED {
    NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while (limit.timeIntervalSinceNow > 0) {
        mpv_event *event = mpv_wait_event(mpv, 0.05);
        if (event->event_id == MPV_EVENT_LOG_MESSAGE) {
            mpv_event_log_message *m = event->data;
            fprintf(stderr, "[%s] %s", m->prefix, m->text);
        }
        @synchronized(CaptureLayer.class) {
            if (frameCount > *seen) {
                *seen = frameCount; // read with the frame: one more may come right after
                return CVPixelBufferRetain(lastFrame);
            }
        }
    }
    return NULL;
}

/// Share of the bytes that differ between two frames, 1 when they cannot be compared.
static double difference(CVPixelBufferRef a, CVPixelBufferRef b) {
    if (!a || !b || CVPixelBufferGetPixelFormatType(a) != CVPixelBufferGetPixelFormatType(b)) return 1;
    size_t differing = 0, total = 0, planes = MAX(CVPixelBufferGetPlaneCount(a), 1);
    CVPixelBufferLockBaseAddress(a, kCVPixelBufferLock_ReadOnly);
    CVPixelBufferLockBaseAddress(b, kCVPixelBufferLock_ReadOnly);
    for (size_t plane = 0; plane < planes; plane++) {
        const uint8_t *x = CVPixelBufferIsPlanar(a) ? CVPixelBufferGetBaseAddressOfPlane(a, plane) : CVPixelBufferGetBaseAddress(a);
        const uint8_t *y = CVPixelBufferIsPlanar(b) ? CVPixelBufferGetBaseAddressOfPlane(b, plane) : CVPixelBufferGetBaseAddress(b);
        size_t strideX = CVPixelBufferIsPlanar(a) ? CVPixelBufferGetBytesPerRowOfPlane(a, plane) : CVPixelBufferGetBytesPerRow(a);
        size_t strideY = CVPixelBufferIsPlanar(b) ? CVPixelBufferGetBytesPerRowOfPlane(b, plane) : CVPixelBufferGetBytesPerRow(b);
        size_t rows = CVPixelBufferIsPlanar(a) ? CVPixelBufferGetHeightOfPlane(a, plane) : CVPixelBufferGetHeight(a);
        size_t used = CVPixelBufferIsPlanar(a) ? CVPixelBufferGetWidthOfPlane(a, plane)
                                              : CVPixelBufferGetWidth(a) * 8; // 64RGBAHalf, the composited format
        for (size_t row = 0; row < rows; row++)
            for (size_t i = 0; i < used; i++, total++) differing += x[row * strideX + i] != y[row * strideY + i];
    }
    CVPixelBufferUnlockBaseAddress(b, kCVPixelBufferLock_ReadOnly);
    CVPixelBufferUnlockBaseAddress(a, kCVPixelBufferLock_ReadOnly);
    return total ? (double)differing / total : 1;
}

/// In pause: the first frame must carry the subtitle, turning the subtitle off must send a bare one.
static void checkOverlay(const char *url, const char *subtitles, NSDictionary<NSString *, NSString *> *options) {
    CaptureLayer *layer = [CaptureLayer layer];
    mpv_handle *mpv = mpv_create();
    int64_t wid = (int64_t)(__bridge void *)layer;
    mpv_set_option(mpv, "wid", MPV_FORMAT_INT64, &wid);
    NSMutableDictionary *all = [@{@"config" : @"no", @"vo" : @"avfoundation", @"avfoundation-composite-osd" : @"yes", @"ao" : @"null",
        @"pause" : @"yes", @"hwdec" : @"no", @"sub-files" : @(subtitles), @"sid" : @"1",
        @"sub-font-size" : @"240"} mutableCopy]; // a third of the height: the clip is 72 lines high
    [all addEntriesFromDictionary:options];
    for (NSString *name in all) {
        int status = mpv_set_option_string(mpv, name.UTF8String, [all[name] UTF8String]);
        if (status < 0) report(NO, [NSString stringWithFormat:@"option %@: %s", name, mpv_error_string(status)]);
    }
    mpv_request_log_messages(mpv, "warn");
    mpv_initialize(mpv);
    const char *load[] = {"loadfile", url, NULL};
    mpv_command(mpv, load);

    int seen = 0;
    CVPixelBufferRef text = nextFrameWithin(mpv, &seen, 20);
    // Lets the redraws that follow the start go by, so the next frame is the one asked for.
    for (CVPixelBufferRef extra; (extra = nextFrameWithin(mpv, &seen, 0.5));) { CVPixelBufferRelease(text); text = extra; }
    char *format = mpv_get_property_string(mpv, "video-out-params/pixelformat");
    NSString *output = @(format ?: "none");
    mpv_free(format);

    mpv_set_property_string(mpv, "sid", "no");
    CVPixelBufferRef removed = nextFrameWithin(mpv, &seen, 5);
    // Skips the frames already here: the next one must come from the seek.
    @synchronized(CaptureLayer.class) { seen = frameCount; }
    // A new draw of the same picture with no subtitle: what both frames are compared with.
    // no-osd, or mpv draws its seek bar on it.
    mpv_command_string(mpv, "no-osd seek 0 absolute+exact");
    CVPixelBufferRef bare = nextFrameWithin(mpv, &seen, 5);

    double drawn = difference(text, bare), left = difference(removed, bare);
    // Letters cover a part of the picture: all of it changing would be a colour shift, not text. Drawing
    // any overlay also rounds about 0.5% of the bytes differently; the letters change more than 4%.
    report(bare && drawn > 0.02 && drawn < 0.6, [NSString stringWithFormat:@"subtitle drawn on a %@ frame (%.1f%% differs)", output, drawn * 100]);
    report(removed && bare && left == 0, removed ? [NSString stringWithFormat:@"subtitle gone when turned off in pause (%.1f%% differs)", left * 100]
                                               : @"subtitle gone when turned off in pause (no new frame)");
    CVPixelBufferRelease(text);
    CVPixelBufferRelease(removed);
    CVPixelBufferRelease(bare);
    mpv_terminate_destroy(mpv);
}

/// name=value arguments from `first` on.
static NSDictionary<NSString *, NSString *> *optionsFrom(int first, int argc, char **argv) {
    NSMutableDictionary *options = [NSMutableDictionary dictionary];
    for (int i = first; i < argc; i++) {
        NSString *option = @(argv[i]);
        NSRange equal = [option rangeOfString:@"="];
        if (equal.location != NSNotFound)
            options[[option substringToIndex:equal.location]] = [option substringFromIndex:equal.location + 1];
    }
    return options;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *mode = argc > 1 ? @(argv[1]) : @"";
        if ([mode isEqual:@"licence"]) checkLicence();
        else if ([mode isEqual:@"features"] && argc > 2) checkFeatures(argv[2]);
        else if ([mode isEqual:@"session"] && argc > 2) checkSession(argv[2]);
        else if ([mode isEqual:@"overlay"] && argc > 3) checkOverlay(argv[2], argv[3], optionsFrom(4, argc, argv));
        else if ([mode isEqual:@"play"] && argc > 2) {
            NSMutableDictionary *options = [@{@"ao" : @"null", @"ao-null-untimed" : @"yes", @"untimed" : @"yes"} mutableCopy];
            [options addEntriesFromDictionary:optionsFrom(3, argc, argv)];
            play(argv[2], options, nil);
        } else {
            fprintf(stderr, "usage: mpvkit-check licence | features <file> | play <url> [name=value...] | session <url> | overlay <url> <subtitles> [name=value...]\n");
            return 2;
        }
    }
    return failures ? 1 : 0;
}
