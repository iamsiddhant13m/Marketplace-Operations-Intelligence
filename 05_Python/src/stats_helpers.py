"""Statistics helpers for Phase 6 (scipy only, no extra packages).

Every function is small and tested on synthetic data with known answers
(see test_stats_helpers.py). Effect sizes are reported next to p-values because with
~100K orders almost any difference is "significant".
"""
import itertools

import numpy as np
from scipy import stats


def holm(pvals):
    """Holm-Bonferroni adjusted p-values (same order as input)."""
    p = np.asarray(pvals, dtype=float)
    m = len(p)
    order = np.argsort(p)
    adj = np.empty(m)
    running = 0.0
    for rank, idx in enumerate(order):
        running = max(running, (m - rank) * p[idx])
        adj[idx] = min(1.0, running)
    return adj


def cliffs_delta(x, y):
    """Cliff's delta from the Mann-Whitney U: P(x>y) - P(x<y). Range -1..1."""
    x, y = np.asarray(x), np.asarray(y)
    u = stats.mannwhitneyu(x, y, alternative="two-sided").statistic
    return 2 * u / (len(x) * len(y)) - 1


def epsilon_squared(h_stat, n, k):
    """Effect size for Kruskal-Wallis: (H - k + 1) / (n - k)."""
    return max(0.0, (h_stat - k + 1) / (n - k))


def cramers_v(table):
    """Cramer's V for a contingency table (bias-uncorrected), with chi-square results."""
    chi2, p, dof, _ = stats.chi2_contingency(table, correction=False)
    n = np.asarray(table).sum()
    r, c = np.asarray(table).shape
    v = np.sqrt(chi2 / (n * (min(r, c) - 1)))
    return chi2, p, dof, v


def wilson_ci(successes, n, z=1.96):
    """Wilson 95% confidence interval for a proportion."""
    if n == 0:
        return (np.nan, np.nan)
    p = successes / n
    denom = 1 + z**2 / n
    centre = (p + z**2 / (2 * n)) / denom
    half = z * np.sqrt(p * (1 - p) / n + z**2 / (4 * n**2)) / denom
    return (centre - half, centre + half)


def two_prop_z(s1, n1, s2, n2):
    """Two-proportion z-test; returns (difference in proportions, two-sided p)."""
    p1, p2 = s1 / n1, s2 / n2
    pooled = (s1 + s2) / (n1 + n2)
    se = np.sqrt(pooled * (1 - pooled) * (1 / n1 + 1 / n2))
    if se == 0:
        return p1 - p2, 1.0
    z = (p1 - p2) / se
    return p1 - p2, 2 * (1 - stats.norm.cdf(abs(z)))


def pairwise_mwu_holm(groups: dict):
    """All pairs Mann-Whitney U with Holm correction. Returns list of (a, b, delta, p_adj)."""
    pairs = list(itertools.combinations(groups.keys(), 2))
    raw, deltas = [], []
    for a, b in pairs:
        raw.append(stats.mannwhitneyu(groups[a], groups[b], alternative="two-sided").pvalue)
        deltas.append(cliffs_delta(groups[a], groups[b]))
    adj = holm(raw)
    return [(a, b, d, p) for (a, b), d, p in zip(pairs, deltas, adj)]


def magnitude(value, kind):
    """Plain-word size label. Rules of thumb, not laws."""
    v = abs(value)
    cuts = {"delta": (0.147, 0.33, 0.474), "eps2": (0.01, 0.08, 0.26),
            "v": (0.1, 0.3, 0.5), "rho": (0.1, 0.3, 0.5)}[kind]
    return "negligible" if v < cuts[0] else "small" if v < cuts[1] else "medium" if v < cuts[2] else "large"
