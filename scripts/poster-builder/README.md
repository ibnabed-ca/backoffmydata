# BackOffMyData poster builder

On macOS with Swift (Xcode or Command Line Tools), keep `poster.sh`, `Poster.swift` and
`Privacy poster eye edit v2.png` together. Tested on macOS 26 with Swift 6.2.
From this folder in Terminal, run

```sh
./poster.sh "Better Buzz coffee shop"
```

To use the interception poster or either GIMP export, pass the PNG as the optional second argument:

```sh
./poster.sh "Library" "Privacy poster interception.png"
./poster.sh "Better Buzz coffee shop" "No art.png"
./poster.sh "Better Buzz coffee shop" "Privacy poster redesign final.png"
```

The bundled interception poster includes a working Better Buzz coffee shop QR code.
Use the command above to replace it with the referral for your location.

The original one-argument command still uses the bundled eye edit. The templates
must retain their filenames and dimensions so the correct placeholder can be selected;
XCF files and PNG sources are never modified. Paths may be absolute or relative to
the shell's current directory. Run `./test-poster.sh` to exercise all four local templates.
The three designs shown above also have copies in `~/Documents/Skydive/`.

The script saves a new PNG in `output/` and prints the location, referral code, decoded
URL and file path. Each filename includes a UUID. The template stays untouched.
The script verifies the QR on the full PNG, checks the white margin and compares
every pixel outside the placeholder. All processing runs locally.

## Campaign codes

The app accepts public labels of 1–64 ASCII letters, digits, underscores or hyphens
starting with a letter or digit. There is no registration step. The script collapses
whitespace, lowercases the name and uses a readable slug plus 12 hexadecimal digits
from a hash of the normalized name. Reuse the same name for the same campaign.
Record the printed code and its location together in your campaign records. Use
distinct names for separate branches. Keep private information out of the name.

The link opens `https://backoffmydataca.com/?referral=<code>`. New users select
**Sign Up**, see the read-only code and choose a product before Stripe Checkout.
The app associates the code with the new account and checkout attempts until the
first confirmed payment. A scan cannot reassign an existing account.

## Before printing

The project's December 25 referral preflight describes a private sandbox with a
pending rollout. Have the site owner confirm that this hostname serves the
referral-enabled checkout to the intended audience. Scan a proof and check that
the signup field shows the printed code. The artwork advertises $7.95 and the
current storefront lists that tier as coming soon. Confirm pricing before distribution.
