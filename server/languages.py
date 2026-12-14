"""Supported caption languages.

Keys are ISO-639-1 codes (what Whisper reports). Values are
(display name, NLLB-200 code used by the translator).
"""

LANGUAGES = {
    "en": ("English", "eng_Latn"),
    "hi": ("Hindi", "hin_Deva"),
    "bn": ("Bengali", "ben_Beng"),
    "ta": ("Tamil", "tam_Taml"),
    "te": ("Telugu", "tel_Telu"),
    "mr": ("Marathi", "mar_Deva"),
    "gu": ("Gujarati", "guj_Gujr"),
    "kn": ("Kannada", "kan_Knda"),
    "ml": ("Malayalam", "mal_Mlym"),
    "pa": ("Punjabi", "pan_Guru"),
    "ur": ("Urdu", "urd_Arab"),
    "es": ("Spanish", "spa_Latn"),
    "fr": ("French", "fra_Latn"),
    "de": ("German", "deu_Latn"),
    "it": ("Italian", "ita_Latn"),
    "pt": ("Portuguese", "por_Latn"),
    "nl": ("Dutch", "nld_Latn"),
    "sv": ("Swedish", "swe_Latn"),
    "pl": ("Polish", "pol_Latn"),
    "uk": ("Ukrainian", "ukr_Cyrl"),
    "ru": ("Russian", "rus_Cyrl"),
    "tr": ("Turkish", "tur_Latn"),
    "ar": ("Arabic", "arb_Arab"),
    "fa": ("Persian", "pes_Arab"),
    "he": ("Hebrew", "heb_Hebr"),
    "zh": ("Chinese", "zho_Hans"),
    "ja": ("Japanese", "jpn_Jpan"),
    "ko": ("Korean", "kor_Hang"),
    "vi": ("Vietnamese", "vie_Latn"),
    "th": ("Thai", "tha_Thai"),
    "id": ("Indonesian", "ind_Latn"),
}
