"""Shared product taxonomy. Only structured signals are accepted, never descriptions."""

import re
import unicodedata
from urllib.parse import unquote, urlsplit

_LOWER = str.maketrans({"I": "ı", "İ": "i"})
_ASCII = str.maketrans("ıüöçşğ", "iuocsg")


def normalize_tr(text):
    """Lowercase in Turkish before removing punctuation, including SKU separators."""
    text = unicodedata.normalize("NFC", str(text or "")).translate(_LOWER).lower()
    return re.sub(r"[\W_]+", " ", text).strip()


def _words(value):
    if isinstance(value, dict):
        return _words(value.get("name"))
    if isinstance(value, (tuple, list)):
        return " ".join(_words(v) for v in value)
    # A store occasionally appends a stock code without a separator (ÇantasıMC2425SY).
    value = re.sub(r"(?<=[a-zıöçşğü])(?=[A-Z]{2,}\d{2,})", " ", str(value or ""))
    text = normalize_tr(value).translate(_ASCII)
    # Preserve compound garment names when slug punctuation becomes whitespace.
    text = re.sub(r"\b(t|sweat) shirts?\b", r"\1shirt", text)
    text = re.sub(r"\bti sort\b", "tisort", text)
    return re.sub(r"\bsweat pants?\b", "sweatpants", text)


def _pattern(words):
    return re.compile(r"\b(?:" + words + r")\b")


# Each expression is bounded on BOTH sides. List inflections explicitly so that
# e.g. 'bag' cannot match 'baggy', nor 'bere' match 'bermuda'.
_RULES = (
    ("Aksesuar", _pattern(
        r"aksesuar(?:lar|i)?|canta(?:si|lari?|li)?|bags?|backpacks?|tote|crossbody|"
        r"messenger|bere(?:si|leri?)?|beanies?|sapka(?:si|lari?)?|caps?|hats?|"
        r"kemer(?:i|leri?|li)?|belts?|corap(?:lari?)?|corabi|socks?|"
        r"gozluk(?:leri?)?|gozlugu|sunglass(?:es)?|cuzdan(?:i|lari?)?|wallets?|"
        r"card ?holders?|kolye(?:si|leri?)?|yuzuk(?:leri?)?|yuzugu|"
        r"bileklik(?:leri?)?|bilekligi|kupe(?:si|leri?)?|atki(?:si)?|sal|"
        r"eldiven(?:i|leri?)?|anahtarlik(?:lari?)?|anahtarligi|bandana|fular|"
        r"keychains?|necklaces?|bracelets?|earrings?|rings?|scarves|scarf|gloves?|"
        r"saat(?:i|leri?)?|watch(?:es)?|kartlik|kravat|pantolon zinciri|"
        r"zincir$|pendant|toka(?= |$)(?! detayli)|grillz|maske(?:si)?|telefon kilifi"
    )),
    ("Takım", _pattern(r"takim(?:i|lari?)?|tracksuits?|set|kombini|^kombin|combo")),
    ("Şort", _pattern(r"sort(?:u|lari?|olon)?|short(?! sleeve[s]?\b)|shorts|bermuda|jorts?")),
    ("Eşofman", _pattern(r"esofman(?:i|lari?)?|joggers?|sweatpants?|track ?pants?")),
    ("Pantolon", _pattern(r"pant[oa]lon(?:u|lari?)?|trousers?|pants?|jeans?|chinos?|slacks")),
    ("Ceket / Mont", _pattern(
        r"ceket(?:i|leri?)?|jackets?|mont(?:u|lari?)?|kaban(?:i)?|palto|coats?|puffer|"
        r"bomber|yelek|vests?|trench(?:coat)?|trenckot|parka|yagmurluk|ruzgarlik|"
        r"windbreaker|blazer|shacket|harrington|varsity"
    )),
    ("Kazak / Triko", _pattern(
        r"kazak(?:lari?)?|triko|knit(?:wear)?|sweaters?|hirka|cardigans?|suveter|bogazli"
    )),
    ("Gömlek", _pattern(r"gomlek(?:leri?)?|shirts?|overshirts?|flannel|oduncu")),
    ("Sweatshirt", _pattern(
        r"sweatshirts?|sweat|hoodies?|kapusonlu|crew ?neck|half zip|quarter zip|"
        r"zip up|fermuarli ust|polar"
    )),
    ("Tişört", _pattern(
        r"tisort(?:u|leri?)?|tshirts?|tees?|polo|atlet|tank top|singlet|long ?sleeves?"
    )),
)
TYPES = tuple(name for name, _ in _RULES) + ("Diğer",)
_FINAL_KOT = _pattern(r"kot$")
_MODIFIER = _pattern(r"kargo|cargo|denim|baggy|parasut|wide leg|pileli")
_BOTTOMS = _pattern(r"alt giyim|alt grup|bottoms?|bottomwear|lower body")
_DEPARTMENTS = {
    "Takım": "Takım",
    "Eşofman": "Alt Giyim",
    "Pantolon": "Alt Giyim",
    "Şort": "Alt Giyim",
    "Aksesuar": "Aksesuar",
    "Ceket / Mont": "Dış Giyim",
}


def _category(words):
    for category, pattern in _RULES:
        if pattern.search(words):
            return category
    # A final 'kot' denotes jeans, unlike 'kot' in 'kot ceket'.
    if _FINAL_KOT.search(words):
        return "Pantolon"
    return None


def categorize(title, product_type="", category_path="", url="", handle=""):
    title_words = _words(title)
    category = _category(title_words)
    if category:
        return category

    # Ignore the hostname, query strings and fragments (tracking / recommendations).
    paths = (_words(unquote(urlsplit(v).path)) for v in (handle, url) if v)
    bottom = False
    for words in (_words(product_type), _words(category_path), *paths):
        if not words:
            continue
        category = _category(words)
        if category:
            return category
        bottom = bottom or bool(_BOTTOMS.search(words))
    return "Pantolon" if bottom and _MODIFIER.search(title_words) else "Diğer"


def assign_category(product, collection=""):
    """Assign only the two taxonomy fields. Never reuse a previously inferred label."""
    category = categorize(
        product["title"],
        product_type=product.get("product_type"),
        category_path=collection or product.get("category_path"),
        url=product.get("product_url") or product.get("url"),
        handle=product.get("handle"),
    )
    product["category"] = category
    product["department"] = _DEPARTMENTS.get(category, "Üst Giyim")
