<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="color-scheme" content="light">
    <title>Copy your AXORA code</title>
    <style>
        * { box-sizing: border-box; }
        body {
            margin: 0;
            min-height: 100vh;
            display: grid;
            place-items: center;
            padding: 24px;
            background: linear-gradient(145deg, #edf4ff 0%, #ffffff 55%, #eaf1ff 100%);
            color: #14213d;
            font-family: Inter, -apple-system, BlinkMacSystemFont, "Segoe UI", Arial, sans-serif;
        }
        .card {
            width: 100%;
            max-width: 440px;
            padding: 42px 34px 34px;
            border: 1px solid #e2eaf7;
            border-radius: 24px;
            background: #ffffff;
            text-align: center;
            box-shadow: 0 24px 70px rgba(31, 78, 150, .12);
        }
        .brand {
            margin-bottom: 34px;
            color: #155eef;
            font-size: 24px;
            font-weight: 850;
            letter-spacing: 3px;
        }
        .eyebrow {
            margin: 0 0 10px;
            color: #155eef;
            font-size: 11px;
            font-weight: 800;
            letter-spacing: 1.8px;
            text-transform: uppercase;
        }
        h1 {
            margin: 0 0 12px;
            font-size: 25px;
            line-height: 1.25;
            letter-spacing: -.6px;
        }
        .description {
            margin: 0 auto 26px;
            max-width: 320px;
            color: #64748b;
            font-size: 14px;
            line-height: 1.7;
        }
        .code {
            margin: 0 0 22px;
            padding: 22px 10px;
            border: 1px solid #d9e4ff;
            border-radius: 16px;
            background: #f1f5ff;
            color: #155eef;
            font-size: 34px;
            font-weight: 850;
            letter-spacing: 9px;
            font-variant-numeric: tabular-nums;
        }
        button {
            width: 100%;
            min-height: 52px;
            border: 0;
            border-radius: 12px;
            background: #155eef;
            color: #ffffff;
            font-size: 15px;
            font-weight: 750;
            cursor: pointer;
            box-shadow: 0 9px 20px rgba(21, 94, 239, .2);
        }
        button:hover { background: #104dcc; }
        button:disabled {
            cursor: not-allowed;
            background: #94a3b8;
            box-shadow: none;
        }
        .status {
            min-height: 22px;
            margin: 14px 0 0;
            color: #16794b;
            font-size: 13px;
            font-weight: 650;
        }
        .note {
            margin: 26px 0 0;
            color: #94a3b8;
            font-size: 11px;
            line-height: 1.6;
        }
        @media (max-width: 420px) {
            .card { padding: 34px 22px 28px; }
            h1 { font-size: 22px; }
            .code { font-size: 29px; letter-spacing: 7px; }
        }
    </style>
</head>
<body>
    <main class="card">
        <div class="brand">AXORA</div>
        <p class="eyebrow">Secure code transfer</p>
        <h1>Copy your AXORA code</h1>
        <p class="description">
            Your six-digit security code is ready. Copy it, return to AXORA, and paste it into the verification screen.
        </p>

        <div class="code" id="otpCode" aria-label="Your six-digit code">••••••</div>

        <button type="button" id="copyCodeButton" disabled>Copy code</button>
        <p class="status" id="copyStatus" role="status" aria-live="polite"></p>

        <p class="note">
            This code is private and expires after 10 minutes. Do not share it with anyone.
            You can close this page after copying.
        </p>
    </main>

    <script>
        (() => {
            const codeElement = document.getElementById('otpCode');
            const copyButton = document.getElementById('copyCodeButton');
            const statusElement = document.getElementById('copyStatus');

            const fragment = new URLSearchParams(window.location.hash.slice(1));
            const code = fragment.get('code') || '';

            // The code is carried in the URL fragment, which is not sent to the server.
            // Remove it from the address bar immediately after reading it.
            window.history.replaceState(
                null,
                document.title,
                window.location.pathname + window.location.search
            );

            if (!/^\d{6}$/.test(code)) {
                codeElement.textContent = '------';
                statusElement.textContent = 'This copy link is invalid. Please use the code in your email.';
                statusElement.style.color = '#b42318';
                return;
            }

            codeElement.textContent = code;
            copyButton.disabled = false;

            copyButton.addEventListener('click', async () => {
                try {
                    if (navigator.clipboard && window.isSecureContext) {
                        await navigator.clipboard.writeText(code);
                    } else {
                        const temporaryInput = document.createElement('textarea');
                        temporaryInput.value = code;
                        temporaryInput.setAttribute('readonly', '');
                        temporaryInput.style.position = 'fixed';
                        temporaryInput.style.opacity = '0';
                        document.body.appendChild(temporaryInput);
                        temporaryInput.select();
                        const copied = document.execCommand('copy');
                        temporaryInput.remove();

                        if (!copied) {
                            throw new Error('Clipboard copy was not available.');
                        }
                    }

                    copyButton.textContent = 'Copied';
                    statusElement.textContent = 'Code copied. Return to AXORA and paste it.';
                } catch (error) {
                    statusElement.style.color = '#b42318';
                    statusElement.textContent = 'Copy was blocked by your browser. Please select the code and copy it manually.';
                }
            });
        })();
    </script>
</body>
</html>
