// Checks a built MPVKit.xcframework from inside a simulator, without an app.
//
//   mpvkit-check licence
//   mpvkit-check features <file>            one "<kind> <name>" per line (decoder, demuxer, filter)
//   mpvkit-check play <url> [name=value...] plays to the end with no output
//   mpvkit-check session <url>              plays on ao_audiounit in a session the host configured
//
// Prints one line per check and exits 1 when one of them fails.
#import <AVFAudio/AVFAudio.h>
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

int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *mode = argc > 1 ? @(argv[1]) : @"";
        if ([mode isEqual:@"licence"]) checkLicence();
        else if ([mode isEqual:@"features"] && argc > 2) checkFeatures(argv[2]);
        else if ([mode isEqual:@"session"] && argc > 2) checkSession(argv[2]);
        else if ([mode isEqual:@"play"] && argc > 2) {
            NSMutableDictionary *options = [@{@"ao" : @"null", @"ao-null-untimed" : @"yes", @"untimed" : @"yes"} mutableCopy];
            for (int i = 3; i < argc; i++) {
                NSString *option = @(argv[i]);
                NSRange equal = [option rangeOfString:@"="];
                if (equal.location != NSNotFound)
                    options[[option substringToIndex:equal.location]] = [option substringFromIndex:equal.location + 1];
            }
            play(argv[2], options, nil);
        } else {
            fprintf(stderr, "usage: mpvkit-check licence | features <file> | play <url> [name=value...] | session <url>\n");
            return 2;
        }
    }
    return failures ? 1 : 0;
}
