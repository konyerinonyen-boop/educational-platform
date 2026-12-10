<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>@yield('title', 'Email verification') — Educational Platform</title>
    <style>
        :root {
            color-scheme: light;
        }

        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }

        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif;
            background: linear-gradient(160deg, #eff6ff 0%, #ffffff 45%, #e0edff 100%);
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            padding: 24px;
            color: #0f172a;
        }

        .card {
            background: #ffffff;
            width: 100%;
            max-width: 440px;
            border-radius: 20px;
            box-shadow: 0 20px 45px -18px rgba(30, 64, 175, 0.28), 0 4px 14px -6px rgba(30, 64, 175, 0.12);
            padding: 48px 36px 40px;
            text-align: center;
            border: 1px solid #e2e8f0;
        }

        .icon-wrap {
            width: 84px;
            height: 84px;
            margin: 0 auto 24px;
            border-radius: 50%;
            display: flex;
            align-items: center;
            justify-content: center;
        }

        .icon-wrap.success {
            background: #dbeafe;
            animation: pop .45s cubic-bezier(.2, 1.4, .4, 1) both;
        }

        .icon-wrap.error {
            background: #fee2e2;
        }

        .icon-wrap svg {
            width: 44px;
            height: 44px;
        }

        @keyframes pop {
            0% {
                transform: scale(.55);
                opacity: 0;
            }

            100% {
                transform: scale(1);
                opacity: 1;
            }
        }

        h1 {
            font-size: 1.45rem;
            font-weight: 700;
            letter-spacing: -.01em;
            margin-bottom: 12px;
        }

        p {
            color: #475569;
            font-size: .975rem;
            line-height: 1.6;
            margin-bottom: 8px;
        }

        .brand {
            display: inline-block;
            margin-bottom: 24px;
            font-size: .8rem;
            font-weight: 700;
            letter-spacing: .12em;
            color: #1d4ed8;
            text-transform: uppercase;
        }

        .actions {
            margin-top: 28px;
        }

        .btn {
            display: inline-block;
            background: #1d4ed8;
            color: #ffffff;
            text-decoration: none;
            font-weight: 600;
            font-size: .95rem;
            padding: 13px 34px;
            border-radius: 999px;
            transition: background .18s ease, transform .18s ease, box-shadow .18s ease;
            box-shadow: 0 8px 18px -8px rgba(29, 78, 216, .55);
        }

        .btn:hover {
            background: #1e40af;
            transform: translateY(-1px);
        }

        .btn:active {
            transform: translateY(0);
        }

        .footer-note {
            margin-top: 26px;
            font-size: .78rem;
            color: #94a3b8;
        }

        @media (max-width: 480px) {
            .card {
                padding: 36px 24px 32px;
            }

            h1 {
                font-size: 1.25rem;
            }
        }
    </style>
</head>

<body>
    <div class="card">
        <span class="brand">Educational Platform</span>
        <div class="icon-wrap {{ $success ? 'success' : 'error' }}">
            @if($success)
                <svg viewBox="0 0 24 24" fill="none" stroke="#1d4ed8" stroke-width="2.4" stroke-linecap="round"
                    stroke-linejoin="round">
                    <path d="M20 6 9 17l-5-5" />
                </svg>
            @else
                <svg viewBox="0 0 24 24" fill="none" stroke="#dc2626" stroke-width="2.2" stroke-linecap="round"
                    stroke-linejoin="round">
                    <circle cx="12" cy="12" r="10" />
                    <path d="M12 8v4" />
                    <path d="M12 16h.01" />
                </svg>
            @endif
        </div>
        <h1>{{ $heading }}</h1>
        <p>{{ $message }}</p>
        <div class="actions">
            @if(!empty($continueUrl))
                <a class="btn" href="{{ $continueUrl }}">Continue to sign in</a>
            @endif
        </div>
        <p class="footer-note">You can close this window if the button does not apply to you.</p>
    </div>
</body>

</html>