# Settings shared by add-video.sh. Edit here, not in the script.

# Output width in px (height follows the aspect ratio, kept even).
WIDTH=1280
# Starting quality: lower = better + bigger. 18-28 is the sensible range.
CRF=24
# x264 preset: slower = smaller file at the same quality.
PRESET=slow
# Size target in MB. If the result is bigger, CRF is raised by 2 and it retries.
MAX_MB=5
# Highest CRF the retry loop may reach before giving up.
MAX_CRF=32

# Leave empty to work the site URL out from the git remote (recommended).
# Set it only if you add a custom domain, e.g. PAGES_URL="https://media.example.com/"
PAGES_URL=""
