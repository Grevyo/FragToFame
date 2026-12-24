class_name Credits
extends RefCounted
## Who made what the game is built from, for the credits screen. The full record with every change is CREDITS.md; the test keeps the
## two in step.

const CC_BY: String = "CC BY 4.0"
const CC_BY_LINK: String = "https://creativecommons.org/licenses/by/4.0/"
## Weapon in the game, title of the model, author.
const WEAPONS: Array[Array] = [
	["Desert Eagle", "Low-Poly Desert Eagle", "TastyTony"], ["G17", "Low-Poly G17", "TastyTony"], ["M1911", "Low-Poly M1911", "TastyTony"],
	["L118A1", "Low-Poly L118A1", "TastyTony"], ["Mk23 SOCOM", "Low-Poly Mk23 Mod0", "notcplkerry"], ["M24", "M24 Low-Poly", "GoldbergR"],
	["SKS", "Russian SKS", "raveenpath45"], ["M14 EBR", "M14 Ebr", "3dartist63"],
]
const KNIVES: Array[String] = ["Low Poly Knife Collection", "BUttERflY_Bee"]
const CHARACTERS: Array[Array] = [["Ultimate Modular Males", "Quaternius", "CC0 1.0"], ["Universal Base Characters", "Quaternius", "CC0 1.0"], ["Creative Characters FREE", "ithappy", "royalty-free"]]
const CHANGES: String = "The weapon models were turned and scaled to fit, most were given a new texture layout so that Coats can be painted on them, and moving parts were separated."
const SQLITE: String = "godot-sqlite by Piet Bronders and Jeroen De Geeter, MIT licence. It contains SQLite, which is in the public domain."
const SQLITE_LICENCE: String = """MIT License

Copyright (c) 2019-2026 Piet Bronders & Jeroen De Geeter

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the \"Software\"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE."""
