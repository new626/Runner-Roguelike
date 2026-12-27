# Kamera

- Verfolgerkamera hinter der Figur, aufgehängt an einem Pivot-Node.
- Beim Level-Übergang (Fall nach unten) dreht der Pivot um 180° oder 90°, möglichst solange die Figur in der Luft ist. Das Momentum bleibt erhalten.
- Weicher Tween oder harter Schnitt ist eine Spieleroption, wegen Übelkeit.
- Screen Shake wird von `combat/` ausgelöst und hier ausgeführt.
- Im Kampf fährt die Kamera heran und hält den nächsten Gegner schräg neben der Figur, danach schwenkt sie zurück in Laufrichtung.
