extends RefCounted
## The public half of the update signing key (tools/update_key.sh). Public by
## design: the app only verifies with it. The private half never leaves
## ~/.argentao/update_key.pem.

const PEM := """
-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEA62vTCi+c+1YT45hsy6f+
SfWTgyZUKLna4rVYfYvHYgG9XkCr/8TJbEqkGACf0FICx1DUKXrZhqtZgzlaNXAl
Q8AytvLzJRN7eNZ+x5afRlMeC8FJdyisLgTYms00FyVvkRw4sjVfQRGPSL7XqvzK
5GfyKLggbWOT6DjZ8ZS6jhOMxV5IHx/pg8MI/Gej5H/ISRGfU0Rku5a/f5fxivQW
rQvBHAGZsrzwBQEtewV/EgQ2dXE6NZP0nsKmXyWeAHLiWPJ0Syd9ZUoUGFU0XwK1
HlgiBdeMefTwr7dDcebO0F7gMm6c6d5eXaSNxlrhUOTgjiTqStG26bPT+4zMmJdY
rlPi2yhP0tHFlWbvws/EIV2lzG177L6HL2qG7qS6fjaEihncgNXf6cxmHGX9ubNo
4vvqadURjPdth9ngWEoP0Yb8uvHyNIdC7AvKWUx1ybXTm6dlMR9jwrxO/iNjSVnB
+6EOPfR7RCCZrpYnzrJ782RYloICG/CogyM2t9ZPCON3AgMBAAE=
-----END PUBLIC KEY-----
"""
