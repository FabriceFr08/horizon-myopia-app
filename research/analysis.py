"""Horizon — analyse des données du mode Recherche.

Reprend la question du mémoire : les habitudes visuelles mesurées
(temps dehors, écran tard le soir, distance, défilement) sont-elles
associées au port d'une correction (proxy de la myopie) ?

Entrées : deux exports CSV de Supabase (tables participants et
daily_aggregates). Sans fichiers, --demo génère des données fictives
pour vérifier que le script fonctionne.

    pip install pandas statsmodels
    python analysis.py participants.csv daily_aggregates.csv
    python analysis.py --demo

Rappel : association ne veut pas dire causalité, et la correction
déclarée n'est qu'un indicateur imparfait de la myopie.
"""

import sys

import numpy as np
import pandas as pd
import statsmodels.formula.api as smf

MIN_DAYS = 7  # jours de mesure minimum pour inclure un participant


def demo_data(n=300, days=21, seed=1):
    rng = np.random.default_rng(seed)
    ages = ["under12", "from12to17", "from18to25", "from26to40", "over40"]
    parents = rng.choice(["none", "one", "both", "unknown"], n, p=[.45, .3, .15, .1])
    outdoor_mu = rng.normal(70, 30, n).clip(5)
    night_mu = rng.gamma(2, 12, n)
    logit = -1.2 + 0.9 * (parents == "one") + 1.6 * (parents == "both") \
        - 0.012 * outdoor_mu + 0.02 * night_mu
    myopic = rng.random(n) < 1 / (1 + np.exp(-logit))
    part = pd.DataFrame({
        "participant_id": [f"p{i:04d}" for i in range(n)],
        "age_group": rng.choice(ages, n),
        "parents_myopic": parents,
        "sibling_myopic": rng.random(n) < .3,
        "correction": np.where(myopic, "glasses", "none"),
    })
    rows = []
    for i in range(n):
        for d in range(days):
            rows.append({
                "participant_id": f"p{i:04d}",
                "day": pd.Timestamp("2027-01-01") + pd.Timedelta(days=d),
                "outdoor_minutes": max(0, rng.normal(outdoor_mu[i], 25)),
                "night_screen_minutes": max(0, rng.normal(night_mu[i], 10)),
                "screen_minutes": max(30, rng.normal(240, 60)),
                "avg_distance_cm": rng.normal(33, 5) if rng.random() < .4 else np.nan,
                "pauses_done": rng.integers(0, 9),
                "scroll_events": rng.integers(100, 2000),
                "scroll_active_minutes": rng.integers(30, 200),
            })
    return part, pd.DataFrame(rows)


def per_participant(daily):
    d = daily.copy()
    measured = (d["screen_minutes"].fillna(0) > 0) | (d["outdoor_minutes"].fillna(0) > 0)
    d = d[measured]
    d["scroll_rate"] = d["scroll_events"] / d["scroll_active_minutes"].replace(0, np.nan)
    agg = d.groupby("participant_id").agg(
        days=("day", "count"),
        outdoor_h=("outdoor_minutes", lambda x: x.mean() / 60),
        night_min=("night_screen_minutes", "mean"),
        screen_h=("screen_minutes", lambda x: x.mean() / 60),
        distance_cm=("avg_distance_cm", "mean"),
        scroll_rate=("scroll_rate", "mean"),
    )
    return agg[agg["days"] >= MIN_DAYS].reset_index()


def odds_ratios(model):
    ci = model.conf_int()
    out = pd.DataFrame({
        "OR": np.exp(model.params),
        "IC95 bas": np.exp(ci[0]),
        "IC95 haut": np.exp(ci[1]),
        "p": model.pvalues,
    })
    return out.drop(index="Intercept").round(3)


def main(argv):
    if argv[:1] == ["--demo"]:
        part, daily = demo_data()
        print("Données FICTIVES (--demo)\n")
    elif len(argv) == 2:
        part = pd.read_csv(argv[0])
        daily = pd.read_csv(argv[1], parse_dates=["day"])
    else:
        print(__doc__)
        return 1

    data = per_participant(daily).merge(part, on="participant_id")
    data["corrected"] = (data["correction"] != "none").astype(int)
    data["parent_myopic"] = data["parents_myopic"].isin(["one", "both"]).astype(int)
    data["night_30"] = data["night_min"] / 30  # OR pour 30 min de plus

    print(f"Participants analysés : {len(data)} (au moins {MIN_DAYS} jours mesurés)")
    print(f"Avec correction : {data['corrected'].mean():.1%}\n")
    print("Moyennes par groupe :")
    print(data.groupby("corrected")[["outdoor_h", "night_min", "screen_h",
                                     "distance_cm", "scroll_rate"]].mean().round(2), "\n")

    if data["corrected"].nunique() < 2 or len(data) < 30:
        print("Trop peu de participants pour une régression.")
        return 0

    model = smf.logit(
        "corrected ~ outdoor_h + night_30 + parent_myopic + C(age_group)",
        data=data,
    ).fit(disp=False)
    print("Régression logistique : correction ~ habitudes + hérédité + âge")
    print("(outdoor_h : par heure dehors en plus ; night_30 : par 30 min d'écran après 22 h)")
    print(odds_ratios(model))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
