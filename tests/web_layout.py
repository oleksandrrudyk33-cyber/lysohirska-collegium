"""Smoke-test the actual WebAssembly game on phone and desktop viewports."""
import functools
import http.server
from pathlib import Path
import threading

from PIL import Image, ImageStat, ImageChops
from selenium.webdriver.common.actions.action_builder import ActionBuilder
import time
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
for width, height in [(390, 844), (1152, 648)]:
    with webdriver.Chrome(options=options) as browser:
        browser.execute_cdp_cmd("Emulation.setDeviceMetricsOverride", {
            "width": width, "height": height, "deviceScaleFactor": 1, "mobile": False})
        browser.get(f"http://127.0.0.1:{server.server_port}")
        wait = WebDriverWait(browser, 75)
        wait.until(lambda d: d.execute_script(
            "return document.querySelector('canvas') && !document.querySelector('#status')"))
        def frame_rendered(driver):
            path = output / f"title-{width}.png"
            driver.save_screenshot(str(path))
            with Image.open(path) as image:
                return max(ImageStat.Stat(image.convert("RGB")).stddev) > 12
        wait.until(frame_rendered)

        def click_first_button(path, top=80, index=0):
            # Locate a visible action by its theme color, outside desktop navigation.
            with Image.open(path) as frame:
                rgb = frame.convert("RGB")
                x = int(width * 0.90)
                rows = [y for y in range(top, height - 30)
                        if all(abs(a - b) < 5 for a, b in zip(rgb.getpixel((x, y)), (41, 54, 68)))]
                runs = []
                for y in rows:
                    if runs and y == runs[-1][-1] + 1:
                        runs[-1].append(y)
                    else:
                        runs.append([y])
                button = [run for run in runs if len(run) >= 25][index]
                assert button, f"No visible action button at {width}"
                cy = button[len(button) // 2]
            actions = ActionBuilder(browser)
            actions.pointer_action.move_to_location(x, cy)
            actions.pointer_action.click()
            actions.perform()

        previous = output / f"title-{width}.png"
        for name in ["courtyard", "campus", "menu", "dialogue"]:
            if name == "menu":
                actions = ActionBuilder(browser)
                actions.pointer_action.move_to_location(50, 32)
                actions.pointer_action.click()
                actions.perform()
            else:
                click_first_button(previous, 240 if width < 720 and name != "courtyard" else 80,
                                   int(name == "dialogue"))
            path = output / f"{name}-{width}.png"
            def changed(driver):
                driver.save_screenshot(str(path))
                with Image.open(previous) as before, Image.open(path) as after:
                    return sum(ImageStat.Stat(ImageChops.difference(
                        before.convert("RGB"), after.convert("RGB"))).mean) > 12
            wait.until(changed)
            time.sleep(2 if name == "campus" else 0.5)
            browser.save_screenshot(str(path))
            if name == "campus":
                with Image.open(path) as frame:
                    assert max(ImageStat.Stat(frame.convert("RGB")).stddev) > 12
            previous = path
server.shutdown()
