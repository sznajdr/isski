import unittest
from unittest.mock import patch
import batch2_speed as b
class TestSpeed(unittest.TestCase):
    def test_strict_history(self):
        h={'A': [('2025-01-01',i,1,1.) for i in range(12)]+[('2025-01-02',13,1,100.)]};self.assertEqual(b.feature(h,'A','2025-01-02'),(10,10/15));self.assertEqual(b.feature(h,'A','2025-01-01'),(0,0));self.assertEqual(b.feature(h,'X','2025-01-02'),(0,0))
    def test_round_gate_minimum_constant_and_identity(self):
        docs=[dict(document_id='d',race_id='1',is_qual='FALSE',session_type='competition',date='2025-01-01')];rows=[]
        for gate,rnd,speeds in [('1','1',[10,11,12,13,14]),('2','1',[40]*5),('1','2',[90,91,92,93]),('3','1',[20,21,22,23])]:
            for i,s in enumerate(speeds):rows.append(dict(document_id='d',race_id='1',round=rnd,gate=gate,speed_kmh=str(s),fis_code=str(i),identity_status='resolved_bib',duplicate_identity='False',status='OK',validation_class='validated'))
        rows.append(dict(rows[-1],identity_status='ambiguous',fis_code='99'));rows.append(dict(rows[-2],speed_kmh='',fis_code='88'))
        with patch.object(b,'read',side_effect=[docs,rows]):h=b.history()
        self.assertEqual(len(h),5);self.assertEqual(len(h['0']),1);self.assertAlmostEqual(h['0'][0][-1],-2/(2.5**.5))
if __name__=='__main__':unittest.main()
