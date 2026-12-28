// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

// Cross-platform 48 kHz mono audio processing in 10 ms blocks.
use sonora::config::{NoiseSuppression, NoiseSuppressionLevel};
use sonora::{AudioProcessing, Config as ProcessingConfig, StreamConfig};

use super::{CHUNK, NoiseLevel};
pub struct Processor(AudioProcessing);

impl Processor {
    pub fn new() -> Option<Self> {
        Some(Self(
            AudioProcessing::builder()
                .capture_config(StreamConfig::new(48000, 1))
                .render_config(StreamConfig::new(48000, 1))
                .build(),
        ))
    }

    pub fn configure(&mut self, echo: bool, noise: NoiseLevel, gain: bool) {
        self.0.apply_config(ProcessingConfig {
            echo_canceller: echo.then(Default::default),
            noise_suppression: match noise {
                NoiseLevel::Off => None,
                NoiseLevel::Low => Some(NoiseSuppression {
                    level: NoiseSuppressionLevel::Low,
                    ..Default::default()
                }),
                NoiseLevel::High => Some(NoiseSuppression {
                    level: NoiseSuppressionLevel::High,
                    ..Default::default()
                }),
            },
            gain_controller2: gain.then(Default::default),
            ..Default::default()
        });
    }

    pub fn render(&mut self, frame: &mut [i16]) {
        let mut reference = [0; CHUNK];
        for block in frame.chunks_exact(CHUNK) {
            let _ = self.0.process_render_i16(block, &mut reference);
        }
    }

    pub fn capture(&mut self, frame: &mut [i16], delay_ms: i32) {
        let mut filtered = [0; CHUNK];
        for block in frame.chunks_exact_mut(CHUNK) {
            let _ = self.0.set_stream_delay_ms(delay_ms);
            if self.0.process_capture_i16(block, &mut filtered).is_ok() {
                block.copy_from_slice(&filtered);
            }
        }
    }
}
