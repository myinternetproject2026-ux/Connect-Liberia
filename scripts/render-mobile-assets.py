from pathlib import Path
import cairosvg
Path('resources').mkdir(exist_ok=True)
cairosvg.svg2png(url='app-icon.svg',write_to='resources/icon.png',output_width=1024,output_height=1024)
cairosvg.svg2png(url='mobile-assets/splash-screen.svg',write_to='resources/splash.png',output_width=1080,output_height=1920)
