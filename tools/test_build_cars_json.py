import json
import unittest

from build_cars_json import OUT_FILE, market_type


class MarketTypeTest(unittest.TestCase):
    def test_assembly_is_domestic(self):
        for status in (
            "پیکاپ مونتاژی/عرضه‌شده در بازار ایران.",
            "مونتاژ و عرضه ایران خودرو",
            "مونتاژ داخلی",
        ):
            with self.subTest(status=status):
                self.assertEqual(market_type(status), "domestic")

    def test_import_and_assembly_are_independent(self):
        self.assertEqual(market_type("وارداتی"), "imported")
        self.assertEqual(market_type("مونتاژ و واردات"), "both")
        self.assertEqual(market_type("مونتاژ داخلی؛ تولید متوقف"), "discontinued")
        self.assertEqual(market_type("حضور در بازار ایران"), "other")

    def test_bundled_market_matches_classifier(self):
        cars = json.loads(OUT_FILE.read_text(encoding="utf-8"))
        for car in cars:
            with self.subTest(car=car["id"]):
                self.assertEqual(car["market"], market_type(car["statusRaw"]))
        t6 = next(car for car in cars if car["id"] == "KMC_T6")
        self.assertEqual(t6["market"], "domestic")


if __name__ == "__main__":
    unittest.main()
