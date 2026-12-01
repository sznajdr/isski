"""Clustered inference helpers for the isski PDF diagnostics.

No scipy dependency beyond :mod:`scipy.stats` for t/normal tails; the repo's
Python side already ships scipy. Estimates are ordinary least squares with a
CR1 cluster-robust covariance (cluster = the next race for next-race targets,
the jump's race for same-race targets).
"""

import numpy as np


def _prep(y, X, add_const):
    y = np.asarray(y, dtype=float)
    X = np.asarray(X, dtype=float)
    if X.ndim == 1:
        X = X[:, None]
    if add_const:
        X = np.column_stack([np.ones(len(y)), X])
    return y, X


def ols_cluster(y, X, groups, names=None, add_const=True):
    """OLS with CR1 cluster-robust SEs.

    Returns a dict: names, beta, se, t, p, n, n_clusters, r2. Rows with a
    non-finite y, X or group are dropped before estimation.
    """
    from scipy import stats as st

    y, X = _prep(y, X, add_const)
    groups = np.asarray(groups)
    ok = np.isfinite(y) & np.all(np.isfinite(X), axis=1)
    if groups.dtype.kind in "OUS":
        ok &= ~np.array([str(g).lower() in ("nan", "none", "") for g in groups])
    y, X, groups = y[ok], X[ok], groups[ok]
    n, k = X.shape
    if names is None:
        names = [f"x{i}" for i in range(k - int(add_const))]
    if add_const:
        names = ["const"] + list(names)
    if n <= k + 1:
        raise ValueError("not enough rows")
    xtx_inv = np.linalg.pinv(X.T @ X)
    beta = xtx_inv @ (X.T @ y)
    resid = y - X @ beta
    # CR1 sandwich
    meat = np.zeros((k, k))
    uniq = np.unique(groups)
    for g in uniq:
        m = groups == g
        xg = X[m]
        ug = resid[m]
        s = xg.T @ ug
        meat += np.outer(s, s)
    G = len(uniq)
    scale = G / max(G - 1, 1) * (n - 1) / max(n - k, 1)
    V = xtx_inv @ meat @ xtx_inv * scale
    se = np.sqrt(np.maximum(np.diag(V), 0.0))
    t = np.divide(beta, se, out=np.full_like(beta, np.nan), where=se > 0)
    p = 2 * st.t.sf(np.abs(t), max(G - 1, 1))
    tss = float(((y - y.mean()) ** 2).sum())
    r2 = 1 - float((resid**2).sum()) / tss if tss > 0 else np.nan
    return dict(names=list(names), beta=beta, se=se, t=t, p=p, V=V,
                n=n, n_clusters=G, r2=r2)


def wald_equal(fit, idx):
    """Wald test that the coefficients at ``idx`` are all equal.

    Returns dict(stat, df, p) for a chi-square test (cluster-robust V).
    """
    from scipy import stats as st

    b = fit["beta"][idx]
    V = fit["V"][np.ix_(idx, idx)]
    m = len(idx)
    if m < 2:
        raise ValueError("need at least two coefficients")
    # contrasts: beta_1 - beta_2, beta_1 - beta_3, ...
    R = np.zeros((m - 1, m))
    for i in range(1, m):
        R[i - 1, 0] = 1.0
        R[i - 1, i] = -1.0
    d = R @ b
    VR = R @ V @ R.T
    stat = float(d @ np.linalg.pinv(VR) @ d)
    return dict(stat=stat, df=m - 1, p=float(st.chi2.sf(stat, m - 1)))


def cluster_bootstrap_mean(values, clusters, n_boot=2000, seed=1):
    """Bootstrap CI for an equal-cluster-weight mean (resample clusters)."""
    v = np.asarray(values, dtype=float)
    c = np.asarray(clusters)
    ok = np.isfinite(v)
    v, c = v[ok], c[ok]
    uniq = np.unique(c)
    if len(uniq) < 3:
        return dict(mean=float(v.mean()) if len(v) else np.nan, lo=np.nan, hi=np.nan, n_clusters=len(uniq))
    sums = np.array([v[c == g].sum() for g in uniq])
    cnts = np.array([(c == g).sum() for g in uniq], dtype=float)
    rng = np.random.default_rng(seed)
    draws = rng.integers(0, len(uniq), size=(n_boot, len(uniq)))
    means = sums[draws].sum(axis=1) / cnts[draws].sum(axis=1)
    return dict(mean=float(v.mean()), lo=float(np.percentile(means, 2.5)),
                hi=float(np.percentile(means, 97.5)), n_clusters=len(uniq))
