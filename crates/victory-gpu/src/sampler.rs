//! Samplers as the host describes them, from the console's sampler
//! description (`CreateSamplerX`), which names the hardware's sampler
//! fields. (Immediate samplers in shader code come decoded with the
//! translation.)

use std::sync::OnceLock;
use std::sync::atomic::{AtomicU32, Ordering::Relaxed};
use windows::Win32::Graphics::Direct3D12::*;

/// The fields both forms share.
#[derive(Debug, Clone, Copy, PartialEq)]
struct Fields {
    /// Point 0, bilinear 1, anisotropic point 2, anisotropic bilinear 3.
    mag: u32,
    min: u32,
    /// None 0, point 1, linear 2.
    mip: u32,
    /// Plain 0, minimum 1, maximum 2.
    mode: u32,
    /// Host address modes.
    address: [u32; 3],
    anisotropy: u32,
    /// Host comparison function.
    compare: u32,
    min_lod: f32,
    max_lod: f32,
    bias: f32,
    border: [f32; 4],
}

impl Fields {
    fn host(&self) -> D3D12_SAMPLER_DESC {
        let linear = |f: u32| u32::from(f == 1 || f == 3);
        let aniso = self.mag >= 2 || self.min >= 2;
        // The console compares when the instruction says so, with the
        // sampler's function; the host needs a comparison sampler for that.
        // A sampler given a real test (less ... greater-or-equal) is one;
        // never, always and none are plain samplers.
        const LESS: u32 = 2;
        const GREATER_EQUAL: u32 = 7;
        let compares = (LESS..=GREATER_EQUAL).contains(&self.compare);
        let reduction = match self.mode {
            1 => 2,
            2 => 3,
            _ => u32::from(compares),
        };
        let filter = if aniso {
            0x55
        } else {
            linear(self.min) << 4 | linear(self.mag) << 2 | u32::from(self.mip == 2)
        };
        let min_lod = finite_lod(self.min_lod, 0.0);
        // Without a mip filter the console clamps sampling to `min_lod`.
        let max_lod = if self.mip == 0 {
            min_lod
        } else {
            finite_lod(self.max_lod, min_lod).max(min_lod)
        };
        D3D12_SAMPLER_DESC {
            Filter: D3D12_FILTER((reduction << 7 | filter) as i32),
            AddressU: address_mode(self.address[0]),
            AddressV: address_mode(self.address[1]),
            AddressW: address_mode(self.address[2]),
            MipLODBias: if self.bias.is_nan() {
                0.0
            } else {
                self.bias
                    .clamp(D3D12_MIP_LOD_BIAS_MIN, D3D12_MIP_LOD_BIAS_MAX)
            },
            MaxAnisotropy: if aniso {
                raised(self.anisotropy.clamp(1, 16), true, anisotropy_floor())
            } else {
                1
            },
            ComparisonFunc: if reduction == 1 {
                D3D12_COMPARISON_FUNC(self.compare as i32)
            } else {
                D3D12_COMPARISON_FUNC_NEVER
            },
            BorderColor: self.border,
            MinLOD: min_lod,
            MaxLOD: max_lod,
        }
    }
}

/// Maps a console address mode to host D3D12. 1 to 5 are the host's own.
/// The gen9 header adds three border variants (`d3d12_xs.h`,
/// `D3D12_TEXTURE_ADDRESS_MODE`): 6 half border, 7 mirror once then border,
/// 8 mirror once then half border. The host has none of them; each becomes
/// its nearest as the shader translator decodes the same hardware modes in
/// immediate samplers (`victory_shader`'s `StaticSampler::from_words`):
/// half border clamps, the mirror-once ones mirror once. Anything else
/// clamps.
fn address_mode(mode: u32) -> D3D12_TEXTURE_ADDRESS_MODE {
    const MIRROR_ONCE_BORDER: u32 = 7;
    const MIRROR_ONCE_HALF_BORDER: u32 = 8;
    match mode {
        1..=5 => D3D12_TEXTURE_ADDRESS_MODE(mode as i32),
        MIRROR_ONCE_BORDER | MIRROR_ONCE_HALF_BORDER => D3D12_TEXTURE_ADDRESS_MODE_MIRROR_ONCE,
        // Half border (6) among them.
        _ => D3D12_TEXTURE_ADDRESS_MODE_CLAMP,
    }
}

/// Sanitizes an LOD bound for D3D12, substituting `fallback` for `NaN` and clamping infinities.
fn finite_lod(value: f32, fallback: f32) -> f32 {
    if value.is_nan() {
        fallback
    } else {
        value.clamp(-D3D12_FLOAT32_MAX, D3D12_FLOAT32_MAX)
    }
}

/// `VICTORY_SECONDARY_BIAS=0` (or `off`) leaves out the title's secondary bias
/// (word 12), as before; on unless so set.
fn secondary_bias_on() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| {
        let off = std::env::var("VICTORY_SECONDARY_BIAS").is_ok_and(|v| {
            matches!(v.trim().to_ascii_lowercase().as_str(), "0" | "off" | "false" | "no")
        });
        if off {
            tracing::info!(
                "samplers: the title's secondary level bias is left out (VICTORY_SECONDARY_BIAS=0)"
            );
        }
        !off
    })
}

/// Logs each new pair of the title's two biases with what the host takes for
/// them (the first 32): the upscaler's is the second (`level_bias`).
fn note_bias(first: f32, second: f32, bias: f32) {
    use std::sync::Mutex;
    static SEEN: Mutex<Vec<(u32, u32)>> = Mutex::new(Vec::new());
    let key = (first.to_bits(), second.to_bits());
    let mut seen = SEEN.lock().unwrap_or_else(|e| e.into_inner());
    if seen.len() < 32 && !seen.contains(&key) {
        seen.push(key);
        tracing::info!(
            first,
            second,
            host = bias,
            "samplers: the title's level bias (its upscaler's is the second)"
        );
    }
}

/// The title's level bias as the host takes it: words 11 and 12 (see
/// [`level_bias`]), the second left out under `VICTORY_SECONDARY_BIAS=0`.
pub(crate) fn title_bias(words: &[u32; 27]) -> f32 {
    let second = if secondary_bias_on() {
        f32::from_bits(words[12])
    } else {
        0.0
    };
    level_bias(f32::from_bits(words[11]), second)
}

/// The host's level bias for the console description's two, its LOD bias
/// (word 11) and its secondary LOD bias (word 12): their sum, within what
/// the host takes.
///
/// The console's sampler has both: `LOD_BIAS` (signed 5.8) and
/// `LOD_BIAS_SEC` (signed 1.4), each added to the computed level. The
/// second holds no more than -2 to 1.9375, so a larger one stops there as
/// the hardware's field does. A word that is no number is no bias.
///
/// The second is where the title puts the bias of its upscaler (-1.58 at
/// two thirds, -2 at half). Left out, every texture is sampled as the
/// render size would sample it, not the output's. Ported from
/// SousaTrashBin/larp 6827d49 / VGLALALA/vodka-rdna abd7f390.
fn level_bias(first: f32, second: f32) -> f32 {
    /// `LOD_BIAS_SEC`'s range: six bits, four of them fraction.
    const SECOND: (f32, f32) = (-2.0, 31.0 / 16.0);
    let number = |v: f32| if v.is_finite() { v } else { 0.0 };
    let sum = number(first) + number(second).clamp(SECOND.0, SECOND.1);
    sum.clamp(D3D12_MIP_LOD_BIAS_MIN, D3D12_MIP_LOD_BIAS_MAX)
}

/// `VICTORY_ANISOTROPY=<2..16>`: dynamic samplers the title made anisotropic
/// filter at this level at least (the console build asks for 2x to 8x):
/// sharper ground and road textures at flat angles; other samplers stay as
/// they are. Unset: 16 on an AMD host, the title's levels elsewhere; `0` or
/// `off` keeps the title's levels. Dynamic heap samplers only (does not
/// alter root-signature static samplers or invalidate pipeline caches).
/// Ported from SousaTrashBin/larp a46b0a1 / VGLALALA/vodka-rdna abd7f390.
pub(crate) fn anisotropy_floor() -> Option<u32> {
    static FLOOR: OnceLock<Option<u32>> = OnceLock::new();
    if let Some(&floor) = FLOOR.get() {
        return floor;
    }
    let text = std::env::var("VICTORY_ANISOTROPY").ok();
    let floor = match text.as_deref() {
        None => {
            if crate::host::made_host().is_none() {
                return None;
            }
            crate::antilag::amd_card().then_some(16)
        }
        text => parse_floor(text),
    };
    *FLOOR.get_or_init(|| {
        if let Some(n) = floor {
            tracing::info!("samplers: anisotropic ones filter at {n}x at least (VICTORY_ANISOTROPY)");
        }
        floor
    })
}

fn parse_floor(text: Option<&str>) -> Option<u32> {
    let n: u32 = text?.trim().trim_end_matches(['x', 'X']).parse().ok()?;
    (2..=16).contains(&n).then_some(n)
}

/// The level a sampler filters at on the host: the title's `level`, raised
/// to `floor` when the sampler is anisotropic (its filter says so and its
/// level is over 1).
pub(crate) fn raised(level: u32, anisotropic: bool, floor: Option<u32>) -> u32 {
    match floor {
        Some(n) if anisotropic && level > 1 => level.max(n).min(16),
        _ => level,
    }
}

/// Raises `MaxAnisotropy` and applies `VICTORY_MIP_BIAS` (when configured) on a
/// host `D3D12_SAMPLER_DESC` created via plain `CreateSampler`.
pub(crate) fn adjust_host_sampler(desc: &mut D3D12_SAMPLER_DESC) {
    let aniso = (desc.Filter.0 & 0x7f) == 0x55;
    if aniso {
        desc.MaxAnisotropy = raised(desc.MaxAnisotropy.clamp(1, 16), true, anisotropy_floor());
    }
    apply_mip_bias(desc, None);
}

/// Active upscaler render-to-display width ratio (`f32::to_bits`, 0 when unset).
static UPSCALER_RATIO: AtomicU32 = AtomicU32::new(0);

/// Records the active upscaler render-to-display width ratio for `VICTORY_MIP_BIAS=auto|auto-soft`.
pub(crate) fn set_upscaler_ratio(ratio: Option<f32>) {
    let bits = ratio
        .filter(|r| r.is_finite() && *r > 0.0)
        .map_or(0, f32::to_bits);
    UPSCALER_RATIO.store(bits, Relaxed);
}

fn upscaler_ratio() -> Option<f32> {
    let bits = UPSCALER_RATIO.load(Relaxed);
    (bits != 0).then(|| f32::from_bits(bits))
}

/// `VICTORY_MIP_BIAS`: opt-in texture LOD mip-bias policy for dynamic samplers
/// (`CreateSamplerX` / `CreateSampler`), off by default.
///
/// - unset / `off`: leaves the title's own bias (`words[11] + clamp(words[12])`) untouched.
/// - `auto`: `NativeBias + log2(render / display) - 1.0` while an upscaler is active,
///   replacing console `words[12]` so it never double-biases and lifts the `-2.0` clamp.
/// - `auto-soft`: `NativeBias + log2(render / display)` (soft bound when `-1.0` shimmers).
/// - `<number>` (e.g. `-0.35`, `-0.5`): adds an explicit offset onto the incoming bias.
#[derive(Debug, Clone, Copy, PartialEq)]
enum MipBiasMode {
    Off,
    Auto,
    AutoSoft,
    Offset(f32),
}

fn parse_mip_bias(value: Option<&str>) -> Option<MipBiasMode> {
    let v = value?.trim().trim_matches('"');
    if v.is_empty() || v.eq_ignore_ascii_case("off") || v.eq_ignore_ascii_case("none") {
        return Some(MipBiasMode::Off);
    }
    if v.eq_ignore_ascii_case("auto") {
        return Some(MipBiasMode::Auto);
    }
    if v.eq_ignore_ascii_case("auto-soft") || v.eq_ignore_ascii_case("soft") {
        return Some(MipBiasMode::AutoSoft);
    }
    let delta: f32 = v.parse().ok()?;
    delta
        .is_finite()
        .then(|| MipBiasMode::Offset(delta.clamp(-16.0, 16.0)))
}

fn mip_bias_mode() -> MipBiasMode {
    static MODE: OnceLock<MipBiasMode> = OnceLock::new();
    *MODE.get_or_init(|| {
        let raw = std::env::var("VICTORY_MIP_BIAS").ok();
        let Some(ref text) = raw else {
            return MipBiasMode::Off;
        };
        match parse_mip_bias(Some(text)) {
            Some(mode) => {
                if mode != MipBiasMode::Off {
                    tracing::info!(?mode, "samplers: texture LOD mip-bias policy enabled (VICTORY_MIP_BIAS)");
                }
                mode
            }
            None => {
                tracing::warn!(
                    value = text.trim(),
                    "VICTORY_MIP_BIAS ignored: expected auto, auto-soft, off, or a finite number"
                );
                MipBiasMode::Off
            }
        }
    })
}

/// Applies `mode` (with active `ratio`) to `desc`, keeping comparison, min/max
/// reduction, flat-LOD (`MinLOD >= MaxLOD`), and non-anisotropic point samplers untouched.
/// When `native_bias` is `Some(word11)`, `Auto`/`AutoSoft` replaces console `words[12]`
/// instead of stacking on top of it (preventing double-biasing).
fn apply_mip_bias_with(
    desc: &mut D3D12_SAMPLER_DESC,
    mode: MipBiasMode,
    ratio: Option<f32>,
    native_bias: Option<f32>,
) {
    if mode == MipBiasMode::Off {
        return;
    }
    let filter = desc.Filter.0 as u32;
    let reduction = (filter >> 7) & 3;
    // Keep comparison, min/max reduction, flat LOD, and pure point samplers untouched.
    if reduction != 0
        || desc.ComparisonFunc != D3D12_COMPARISON_FUNC_NEVER
        || desc.MinLOD >= desc.MaxLOD
        || ((filter & 0x40) == 0 && (filter & 0x14) == 0)
    {
        return;
    }
    let log = |r: Option<f32>| r.filter(|v| v.is_finite() && *v > 0.0).map(f32::log2);
    let new_bias = match mode {
        MipBiasMode::Off => return,
        MipBiasMode::Auto => {
            let Some(l) = log(ratio) else { return };
            let base = native_bias.unwrap_or(desc.MipLODBias);
            (if base.is_finite() { base } else { 0.0 }) + (l - 1.0)
        }
        MipBiasMode::AutoSoft => {
            let Some(l) = log(ratio) else { return };
            let base = native_bias.unwrap_or(desc.MipLODBias);
            (if base.is_finite() { base } else { 0.0 }) + l
        }
        MipBiasMode::Offset(delta) => {
            let base = if desc.MipLODBias.is_finite() { desc.MipLODBias } else { 0.0 };
            base + delta
        }
    };
    if new_bias.is_finite() {
        desc.MipLODBias = new_bias.clamp(D3D12_MIP_LOD_BIAS_MIN, D3D12_MIP_LOD_BIAS_MAX);
    }
}

fn apply_mip_bias(desc: &mut D3D12_SAMPLER_DESC, native_bias: Option<f32>) {
    let mode = mip_bias_mode();
    if mode == MipBiasMode::Off {
        return;
    }
    apply_mip_bias_with(desc, mode, upscaler_ratio(), native_bias);
}

/// The console's sampler description (27 words): flags, magnification,
/// minification, mip and depth filters, filter mode, three address modes,
/// minimum and maximum LOD, LOD bias, secondary bias, anisotropy, its bias
/// and threshold, comparison, border color, then tuning words.
pub(crate) fn console(words: &[u32; 27]) -> D3D12_SAMPLER_DESC {
    let f = |i: usize| f32::from_bits(words[i]);
    let mut desc = Fields {
        mag: words[1],
        min: words[2],
        mip: words[3],
        mode: words[5],
        address: [words[6], words[7], words[8]],
        min_lod: f(9),
        max_lod: f(10),
        bias: {
            let bias = title_bias(words);
            note_bias(f(11), f(12), bias);
            bias
        },
        anisotropy: words[13],
        compare: words[16],
        border: [f(17), f(18), f(19), f(20)],
    }
    .host();
    let native_first = f(11);
    apply_mip_bias(
        &mut desc,
        Some(if native_first.is_finite() { native_first } else { 0.0 }),
    );
    desc
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn console_descriptions_decode() {
        let mut w = [0u32; 27];
        w[1] = 1; // bilinear magnification
        w[2] = 0; // point minification
        w[3] = 2; // linear mips
        w[6..9].copy_from_slice(&[3, 3, 3]);
        w[10] = 1000.0f32.to_bits();
        let d = console(&w);
        assert_eq!(d.Filter.0, 0x5, "min point, mag and mip linear");
        assert_eq!(d.AddressW, D3D12_TEXTURE_ADDRESS_MODE_CLAMP);
        assert_eq!(d.MaxLOD, 1000.0);
        // A less-or-equal test makes a comparison sampler; never does not.
        w[16] = 4;
        assert_eq!(console(&w).Filter.0, 0x85);
        assert_eq!(console(&w).ComparisonFunc, D3D12_COMPARISON_FUNC_LESS_EQUAL);
        w[16] = 1;
        assert_eq!(console(&w).Filter.0, 0x5);
    }

    #[test]
    fn mip_none_clamps_to_min_lod_and_inverted_lod_range_clamps() {
        let mut w = [0u32; 27];
        w[3] = 0; // mip none
        w[9] = 3.0f32.to_bits();
        w[10] = 8.0f32.to_bits();
        let d = console(&w);
        assert_eq!((d.MinLOD, d.MaxLOD), (3.0, 3.0));

        w[9] = f32::NAN.to_bits();
        w[10] = 8.0f32.to_bits();
        let d = console(&w);
        assert_eq!((d.MinLOD, d.MaxLOD), (0.0, 0.0));

        w[9] = f32::INFINITY.to_bits();
        w[10] = 8.0f32.to_bits();
        let d = console(&w);
        assert_eq!((d.MinLOD, d.MaxLOD), (D3D12_FLOAT32_MAX, D3D12_FLOAT32_MAX));

        w[3] = 2; // linear mips
        w[9] = 4.0f32.to_bits();
        w[10] = 1.0f32.to_bits();
        let d = console(&w);
        assert_eq!((d.MinLOD, d.MaxLOD), (4.0, 4.0));

        w[9] = f32::NAN.to_bits();
        w[10] = f32::INFINITY.to_bits();
        let d = console(&w);
        assert_eq!((d.MinLOD, d.MaxLOD), (0.0, D3D12_FLOAT32_MAX));

        w[9] = 2.5f32.to_bits();
        w[10] = f32::NAN.to_bits();
        let d = console(&w);
        assert_eq!((d.MinLOD, d.MaxLOD), (2.5, 2.5));

        w[9] = f32::NEG_INFINITY.to_bits();
        w[10] = f32::NEG_INFINITY.to_bits();
        let d = console(&w);
        assert_eq!(
            (d.MinLOD, d.MaxLOD),
            (-D3D12_FLOAT32_MAX, -D3D12_FLOAT32_MAX)
        );
    }

    #[test]
    fn bias_address_and_comparison_stay_in_host_bounds() {
        let mut w = [0u32; 27];
        w[6..9].copy_from_slice(&[0, 6, 3]);
        w[11] = 24.0f32.to_bits();
        w[16] = 99;
        let d = console(&w);
        assert_eq!(d.MipLODBias, D3D12_MIP_LOD_BIAS_MAX);
        assert_eq!(
            [d.AddressU, d.AddressV, d.AddressW],
            [D3D12_TEXTURE_ADDRESS_MODE_CLAMP; 3]
        );
        assert_eq!(d.ComparisonFunc, D3D12_COMPARISON_FUNC_NEVER);

        w[11] = (-24.0f32).to_bits();
        w[5] = 1; // minimum reduction
        w[16] = 4; // less-or-equal, ignored when reduction != 1
        let d = console(&w);
        assert_eq!(d.MipLODBias, D3D12_MIP_LOD_BIAS_MIN);
        assert_eq!(d.ComparisonFunc, D3D12_COMPARISON_FUNC_NEVER);

        w[11] = f32::NAN.to_bits();
        w[5] = 0; // plain mode, reduction == 1 from compare == 4
        w[6..9].copy_from_slice(&[1, 4, 5]);
        w[16] = 4;
        let d = console(&w);
        assert_eq!(d.MipLODBias, 0.0);
        assert_eq!(
            [d.AddressU, d.AddressV, d.AddressW],
            [
                D3D12_TEXTURE_ADDRESS_MODE_WRAP,
                D3D12_TEXTURE_ADDRESS_MODE_BORDER,
                D3D12_TEXTURE_ADDRESS_MODE_MIRROR_ONCE,
            ]
        );
        assert_eq!(d.ComparisonFunc, D3D12_COMPARISON_FUNC_LESS_EQUAL);
    }

    /// The console's own border modes (6 to 8) become what immediate
    /// samplers of the same hardware modes become; unknown ones clamp.
    #[test]
    fn console_border_modes_take_their_nearest() {
        let mut w = [0u32; 27];
        w[6..9].copy_from_slice(&[7, 8, 9]);
        let d = console(&w);
        assert_eq!(
            [d.AddressU, d.AddressV, d.AddressW],
            [
                D3D12_TEXTURE_ADDRESS_MODE_MIRROR_ONCE,
                D3D12_TEXTURE_ADDRESS_MODE_MIRROR_ONCE,
                D3D12_TEXTURE_ADDRESS_MODE_CLAMP,
            ]
        );
        w[6] = 6;
        assert_eq!(console(&w).AddressU, D3D12_TEXTURE_ADDRESS_MODE_CLAMP);
    }

    /// A console description with these two bias words and nothing else.
    fn described(first: f32, second: f32) -> [u32; 27] {
        let mut words = [0u32; 27];
        words[11] = first.to_bits();
        words[12] = second.to_bits();
        words
    }

    #[test]
    fn the_secondary_bias_reaches_the_host_sampler() {
        // As the title writes its upscaler's bias: the second word alone.
        assert_eq!(title_bias(&described(0.0, -2.0)), -2.0);
        assert_eq!(title_bias(&described(0.0, -1.585)), -1.585);
        assert_eq!(console(&described(0.0, -1.585)).MipLODBias, -1.585);
        // A description with none has none.
        assert_eq!(title_bias(&described(0.0, 0.0)), 0.0);
        // The first alone, as before, and the two together.
        assert_eq!(title_bias(&described(0.5, 0.0)), 0.5);
        assert_eq!(title_bias(&described(0.5, -1.5)), -1.0);
    }

    #[test]
    fn a_bias_stays_within_what_the_hardware_and_the_host_take() {
        // The second stops at its field's ends.
        assert_eq!(level_bias(0.0, -2.585), -2.0);
        assert_eq!(level_bias(0.0, 3.0), 1.9375);
        // The sum stops at the host's.
        assert_eq!(level_bias(-15.0, -2.0), -16.0);
        assert_eq!(level_bias(15.0, 1.0), 15.99);
        // A word that is no number is none.
        assert_eq!(level_bias(f32::NAN, -2.0), -2.0);
        assert_eq!(level_bias(0.5, f32::INFINITY), 0.5);
    }

    #[test]
    fn the_anisotropy_switch_reads_a_level_from_2_to_16() {
        assert_eq!(parse_floor(None), None);
        assert_eq!(parse_floor(Some("16")), Some(16));
        assert_eq!(parse_floor(Some(" 8x ")), Some(8));
        for bad in ["", "0", "1", "17", "on", "off", "-4"] {
            assert_eq!(parse_floor(Some(bad)), None, "{bad}");
        }
    }

    #[test]
    fn only_anisotropic_samplers_are_raised_and_never_lowered() {
        assert_eq!(raised(4, true, None), 4);
        assert_eq!(raised(4, true, Some(16)), 16);
        assert_eq!(raised(2, true, Some(8)), 8);
        assert_eq!(raised(16, true, Some(8)), 16);
        assert_eq!(raised(1, true, Some(16)), 1);
        assert_eq!(raised(4, false, Some(16)), 4);
    }

    #[test]
    fn mip_bias_parses_and_deduplicates_console_secondary_bias() {
        assert_eq!(parse_mip_bias(Some("off")), Some(MipBiasMode::Off));
        assert_eq!(parse_mip_bias(Some("auto")), Some(MipBiasMode::Auto));
        assert_eq!(parse_mip_bias(Some("AUTO-SOFT")), Some(MipBiasMode::AutoSoft));
        assert_eq!(parse_mip_bias(Some("-0.5")), Some(MipBiasMode::Offset(-0.5)));
        assert_eq!(parse_mip_bias(Some("nan")), None);

        // Bilinear + linear mips sampler with console secondary bias = -1.585 and word 11 = 0.0.
        let mut w = [0u32; 27];
        w[1] = 1;
        w[2] = 1;
        w[3] = 2;
        w[10] = 1000.0f32.to_bits();
        w[12] = (-1.585f32).to_bits();
        let base = console(&w);

        // Auto replaces word 12 (never double-biases): log2(0.5) - 1.0 = -2.0.
        let mut d = base;
        apply_mip_bias_with(&mut d, MipBiasMode::Auto, Some(0.5), Some(0.0));
        assert!((d.MipLODBias - (-2.0)).abs() < 1e-4, "got {}", d.MipLODBias);

        // Auto at Ultra Performance (1/3) lifts console's -2.0 clamp to -2.585.
        let mut d = base;
        apply_mip_bias_with(&mut d, MipBiasMode::Auto, Some(1.0 / 3.0), Some(0.0));
        assert!((d.MipLODBias - (-2.58496)).abs() < 1e-3, "got {}", d.MipLODBias);

        // Explicit offset adds onto incoming bias (-1.585 + -0.5 = -2.085).
        let mut d = base;
        apply_mip_bias_with(&mut d, MipBiasMode::Offset(-0.5), Some(0.667), Some(0.0));
        assert!((d.MipLODBias - (-2.085)).abs() < 1e-3, "got {}", d.MipLODBias);

        // Comparison, reduction, flat-LOD, and point samplers stay untouched.
        for mut skip in [
            { let mut x = w; x[16] = 4; console(&x) },
            { let mut x = w; x[5] = 1; console(&x) },
            { let mut x = w; x[3] = 0; console(&x) },
            { let mut x = w; x[1] = 0; x[2] = 0; console(&x) },
        ] {
            let before = skip.MipLODBias;
            apply_mip_bias_with(&mut skip, MipBiasMode::Offset(-1.0), Some(0.5), Some(0.0));
            assert_eq!(skip.MipLODBias, before);
        }
    }
}
