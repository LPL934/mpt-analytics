"""Dates commerciales françaises utilisées par la saisonnalité du simulateur."""

from datetime import date, timedelta


def easter(year: int) -> date:
    """Dimanche de Pâques (algorithme grégorien anonyme)."""
    a = year % 19
    b, c = divmod(year, 100)
    d, e = divmod(b, 4)
    f = (b + 8) // 25
    g = (b - f + 1) // 3
    h = (19 * a + b - d - g + 15) % 30
    i, k = divmod(c, 4)
    l = (32 + 2 * e + 2 * i - h - k) % 7
    m = (a + 11 * h + 22 * l) // 451
    month, day = divmod(h + l - 7 * m + 114, 31)
    return date(year, month, day + 1)


def fete_des_meres(year: int) -> date:
    """Dernier dimanche de mai, ou premier dimanche de juin s'il tombe le jour de la Pentecôte."""
    last_may = date(year, 5, 31)
    last_sunday = last_may - timedelta(days=(last_may.weekday() - 6) % 7)
    pentecote = easter(year) + timedelta(days=49)
    return last_sunday + timedelta(days=7) if last_sunday == pentecote else last_sunday


def saint_valentin(year: int) -> date:
    return date(year, 2, 14)


def in_window(d: date, target: date, days_before: int) -> bool:
    return target - timedelta(days=days_before) <= d <= target


def seasonality_factor(metier: str, d: date, rules: list[dict]) -> float:
    """Multiplicateur du nombre d'arrêts pour un métier un jour donné."""
    factor = 1.0
    for r in rules:
        if r["metier"] != metier:
            continue
        rule = r["rule"]
        if rule == "saint_valentin" and in_window(d, saint_valentin(d.year), r["days_before"]):
            factor *= r["factor"]
        elif rule == "fete_des_meres" and in_window(d, fete_des_meres(d.year), r["days_before"]):
            factor *= r["factor"]
        elif rule == "weekend" and d.isoweekday() >= 6:
            factor *= r["factor"]
        elif rule == "december" and d.month == 12:
            factor *= r["factor"]
    return factor


def jours_feries(year: int) -> dict[date, str]:
    """Jours fériés nationaux en France métropolitaine."""
    p = easter(year)
    return {
        date(year, 1, 1): "Jour de l'an",
        p + timedelta(days=1): "Lundi de Pâques",
        date(year, 5, 1): "Fête du Travail",
        date(year, 5, 8): "Victoire 1945",
        p + timedelta(days=39): "Ascension",
        p + timedelta(days=50): "Lundi de Pentecôte",
        date(year, 7, 14): "Fête nationale",
        date(year, 8, 15): "Assomption",
        date(year, 11, 1): "Toussaint",
        date(year, 11, 11): "Armistice 1918",
        date(year, 12, 25): "Noël",
    }
