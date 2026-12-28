// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! FFmpeg lists AVFoundation screens in the camera section. Never let a
//! camera selection resolve to a display, a device index or an audio source.
pub(crate) fn video_names(list: &str, mac: bool, screen: bool) -> Vec<String> {
    if screen && !mac {
        return Vec::new();
    }
    let lines = if mac {
        let Some((_, video)) = list.split_once("AVFoundation video devices:") else {
            return Vec::new();
        };
        video
            .split("AVFoundation audio devices:")
            .next()
            .unwrap_or_default()
    } else {
        list
    };
    lines
        .lines()
        .filter_map(|line| {
            let name = if mac {
                let (index, name) = line.split_once("] [")?.1.split_once("] ")?;
                index.parse::<u32>().ok()?;
                if name.starts_with("Capture screen ") != screen
                    || name.parse::<u32>().is_ok()
                    || name.contains(':')
                    || name == "default"
                {
                    return None;
                }
                name
            } else {
                line.split_once('"')?
                    .1
                    .trim_end()
                    .strip_suffix("\" (video)")?
            };
            (!name.is_empty()).then(|| name.to_owned())
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::video_names;
    #[test]
    fn avfoundation_separates_cameras_screens_and_audio() {
        let list = "[AVFoundation @ 0] AVFoundation video devices:\n\
            [AVFoundation @ 0] [0] Built-in camera\n\
            [AVFoundation @ 0] [1] Capture screen 0\n\
            [AVFoundation @ 0] [2] 1\n\
            [AVFoundation @ 0] [3] default\n\
            [AVFoundation @ 0] [4] Camera:Mic\n\
            [AVFoundation @ 0] AVFoundation audio devices:\n\
            [AVFoundation @ 0] [0] Built-in microphone";
        assert_eq!(video_names(list, true, false), ["Built-in camera"]);
        assert_eq!(video_names(list, true, true), ["Capture screen 0"]);
        assert!(video_names("unexpected output", true, false).is_empty());
    }

    #[test]
    fn directshow_only_accepts_video_devices() {
        let list = "[dshow @ 0] \"USB Cam\" (video)\r\n\
            [dshow @ 0] Alternative name \"@device_pnp\"\r\n\
            [dshow @ 0] \"Mic\" (audio)\r\n";
        assert_eq!(video_names(list, false, false), ["USB Cam"]);
        assert!(video_names(list, false, true).is_empty());
    }
}
