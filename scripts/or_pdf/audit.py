"""Offline research-readiness audit; never treats quarantined rows as features."""
import argparse
from pathlib import Path
import pandas as pd


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', required=True)
    args = ap.parse_args()
    out = Path(args.out)
    jumps = pd.read_csv(out / 'jumps.csv', dtype=str).fillna('')
    judges = pd.read_csv(out / 'judges.csv', dtype=str).fillna('')
    docs = pd.read_csv(out / 'documents.csv', dtype=str).fillna('')
    inputs = pd.read_csv(out / 'input_manifest.csv', dtype=str).fillna('')
    diagnostics = pd.read_csv(out / 'diagnostics.csv', dtype=str).fillna('')
    keys = ['race_id', 'document_id', 'round', 'bib']
    good = jumps[jumps.validation_class == 'validated'].copy()
    # Research exports explicitly exclude all other classes, not just flag them.
    good.to_csv(out / 'jumps_validated.csv', index=False)
    good_judges = judges.merge(good[keys].drop_duplicates(), on=keys, how='inner')
    good_judges.to_csv(out / 'judges_validated.csv', index=False)
    counts = good_judges.groupby(keys).size()
    if len(good) and (len(counts) != len(good) or not counts.eq(5).all()):
        raise RuntimeError('Validated observation lacks exactly five marks')
    measured = {
        'frozen_documents': len(inputs), 'parsed_documents': len(docs),
        'parsed_jump_rows': len(jumps), 'validated_jump_rows': len(good),
        'validated_judge_rows': len(good_judges), 'diagnostic_rows': len(diagnostics),
        'failed_or_missing_documents': len(set(inputs.document_id) - set(docs.document_id)),
    }
    pd.DataFrame([measured]).to_csv(out / 'readiness_summary.csv', index=False)
    print(measured)
    print('Validation classes:', jumps.validation_class.value_counts().to_dict())
    print('Diagnostics:', diagnostics.issue.value_counts().to_dict())
    docs[['race_id', 'document_id', 'layout_variant', 'season', 'gender', 'hill_type', 'session_type']].merge(
        good.groupby(['race_id', 'document_id']).size().rename('validated_rows').reset_index(),
        how='left', on=['race_id', 'document_id']).fillna({'validated_rows': 0}).to_csv(
            out / 'document_readiness.csv', index=False)


if __name__ == '__main__':
    main()
