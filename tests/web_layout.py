"""Smoke-test the actual WebAssembly game on phone and desktop viewports."""
import functools
import http.server
from pathlib import Path
import threading

from PIL import Image, ImageStat
from selenium import webdriver
from selenium.webdriver.support.ui import WebDriverWait

output = Path("build/screens")
output.mkdir(parents=True, exist_ok=True)
handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory="build/web")
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
options = webdriver.ChromeOptions()
for flag in ["--headless=new", "--no-sandbox", "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"]:
    options.add_argument(flag)
with webdriver.Chrome(options=options) as browser:
    for width, height in [(390, 844), (1152, 648)]:
        browser.execute_cdp_cmd("Emulation.setDeviceMetricsOverride", {
            "width": width, "height": height, "deviceScaleFactor": 1, "mobile": False})
        browser.get(f"http://127.0.0.1:{server.server_port}")
        wait = WebDriverWait(browser, 75)
        wait.until(lambda d: d.execute_script(
            "return document.querySelector('canvas') && getComputedStyle(document.querySelector('#status')).visibility === 'hidden'"))
        def frame_rendered(driver):
            path = output / f"title-{width}.png"
            driver.save_screenshot(str(path))
            with Image.open(path) as image:
                return max(ImageStat.Stat(image.convert("RGB")).stddev) > 12
        wait.until(frame_rendered)
server.shutdown()
