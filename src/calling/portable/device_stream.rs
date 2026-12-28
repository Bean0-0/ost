// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

use super::*;
#[cfg(not(target_os = "linux"))]
// WASAPI and Core Audio commonly expose interleaved float data. Keep the
// OS mix format and let OST handle channel layout and rate conversion.
pub(super) fn pick_config(
    device: &Device,
    input: bool,
) -> Option<(StreamConfig, u32, SampleFormat)> {
    let native = if input {
        device.default_input_config()
    } else {
        device.default_output_config()
    }
    .ok()?;
    let format = native.sample_format();
    let rate = native.sample_rate();
    if !matches!(
        format,
        SampleFormat::I16 | SampleFormat::F32 | SampleFormat::I32 | SampleFormat::F64
    ) || rate < 8000
        || native.channels() == 0
    {
        return None;
    }
    Some((native.into(), rate, format))
}

pub(super) fn input_stream(
    device: &Device,
    format: SampleFormat,
    config: StreamConfig,
    mut capture: impl FnMut(&[i16], &cpal::InputCallbackInfo) + Send + 'static,
    error: impl FnMut(cpal::Error) + Send + 'static,
    wait: Option<std::time::Duration>,
) -> Result<cpal::Stream, cpal::Error> {
    use cpal::Sample;
    let mut scratch = Vec::new();
    macro_rules! convert {
        ($sample:ty) => {
            device.build_input_stream(
                config,
                move |data: &[$sample], info| {
                    scratch.clear();
                    scratch.extend(data.iter().map(|x| x.to_sample::<i16>()));
                    capture(&scratch, info);
                },
                error,
                wait,
            )
        };
    }
    match format {
        SampleFormat::F32 => convert!(f32),
        SampleFormat::F64 => convert!(f64),
        SampleFormat::I32 => convert!(i32),
        _ => device.build_input_stream(config, capture, error, wait),
    }
}

pub(super) fn output_stream(
    device: &Device,
    format: SampleFormat,
    config: StreamConfig,
    mut render: impl FnMut(&mut [i16], &cpal::OutputCallbackInfo) + Send + 'static,
    error: impl FnMut(cpal::Error) + Send + 'static,
    wait: Option<std::time::Duration>,
) -> Result<cpal::Stream, cpal::Error> {
    use cpal::Sample;
    let mut scratch = Vec::new();
    macro_rules! convert {
        ($sample:ty) => {
            device.build_output_stream(
                config,
                move |data: &mut [$sample], info| {
                    scratch.resize(data.len(), 0);
                    render(&mut scratch, info);
                    for (out, source) in data.iter_mut().zip(&scratch) {
                        *out = source.to_sample::<$sample>();
                    }
                },
                error,
                wait,
            )
        };
    }
    match format {
        SampleFormat::F32 => convert!(f32),
        SampleFormat::F64 => convert!(f64),
        SampleFormat::I32 => convert!(i32),
        _ => device.build_output_stream(config, render, error, wait),
    }
}
