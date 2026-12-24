"""Run: python 05_Python/src/test_stats_helpers.py  -> prints ALL TESTS PASSED"""
import numpy as np
from stats_helpers import *

# Holm: known textbook example
assert np.allclose(holm([0.01, 0.04, 0.03]), [0.03, 0.06, 0.06])
# Cliff's delta: fully separated groups -> +1 / -1, identical -> 0
assert cliffs_delta([5, 6, 7], [1, 2, 3]) == 1.0 and cliffs_delta([1, 2, 3], [5, 6, 7]) == -1.0
assert abs(cliffs_delta([1, 2, 3], [1, 2, 3])) < 1e-12
# Epsilon-squared: H = k-1 (null expectation) -> 0
assert epsilon_squared(2, 100, 3) == 0.0
# Cramer's V: perfect association 2x2 -> 1 ; independence -> 0
chi2, p, dof, v = cramers_v(np.array([[50, 0], [0, 50]])); assert abs(v - 1) < 1e-9
chi2, p, dof, v = cramers_v(np.array([[25, 25], [25, 25]])); assert v < 1e-9
# Wilson CI: 50/100 -> centred near .5 and contains .5
lo, hi = wilson_ci(50, 100); assert lo < 0.5 < hi and abs((lo + hi) / 2 - 0.5) < 0.01
# two proportion z: equal -> p=1, very different -> tiny p
assert two_prop_z(10, 100, 10, 100)[1] == 1.0 and two_prop_z(5, 1000, 100, 1000)[1] < 1e-6
# pairwise
res = pairwise_mwu_holm({"a": [1, 2, 3, 4, 5, 6], "b": [10, 11, 12, 13, 14, 15], "c": [1, 2, 3, 4, 5, 6]})
assert len(res) == 3
assert magnitude(0.5, "delta") == "large" and magnitude(0.005, "eps2") == "negligible"
print("ALL TESTS PASSED")
