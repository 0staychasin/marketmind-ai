import unittest
from app.recommender import recommend_products
class RecommendationTests(unittest.TestCase):
 def test_matching_interests_rank_first(self):
  c={"interests":"teknologji,audio"}; p=[{"id":1,"name":"Headphones","category":"Tech","price":10,"tags":"teknologji,audio","sales_count":1},{"id":2,"name":"Shoes","category":"Fashion","price":20,"tags":"mode","sales_count":50}]
  r=recommend_products(c,p); self.assertEqual(r[0]["id"],1); self.assertEqual(r[0]["matched_interests"],["audio","teknologji"])
 def test_result_is_limited(self):
  c={"interests":"tech"}; p=[{"id":i,"name":str(i),"category":"x","price":1,"tags":"tech","sales_count":0} for i in range(8)]
  self.assertEqual(len(recommend_products(c,p,limit=3)),3)
if __name__=="__main__": unittest.main()
