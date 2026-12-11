<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta name="color-scheme" content="light">
    <meta name="supported-color-schemes" content="light">
    <title>{{ $emailTitle ?? 'Educational Platform' }}</title>
</head>
<body style="margin:0; padding:0; background-color:#F3F6FB; font-family:Arial, Helvetica, sans-serif; color:#26364B;">

    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#F3F6FB; padding:36px 12px;">
        <tr>
            <td align="center">

                <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:600px; background-color:#FFFFFF; border-radius:14px; overflow:hidden;">

                    <!-- Brand header -->
                    <tr>
                        <td align="center" style="background-color:#123B70; padding:30px 24px;">
                            <table role="presentation" cellpadding="0" cellspacing="0" border="0">
                                <tr>
                                    <td align="center" width="46" height="46" style="width:46px; height:46px; background-color:#FFFFFF; border-radius:12px; color:#123B70; font-size:25px; font-weight:700;">
                                        E
                                    </td>
                                </tr>
                            </table>

                            <h1 style="margin:14px 0 5px; color:#FFFFFF; font-size:23px; line-height:30px; font-weight:700;">
                                {{ config('app.name', 'Educational Platform') }}
                            </h1>

                            <p style="margin:0; color:#DCEAFF; font-size:10px; letter-spacing:2px; font-weight:600;">
                                LEARN. PRACTICE. ACHIEVE.
                            </p>
                        </td>
                    </tr>

                    <!-- Main content -->
                    <tr>
                        <td style="padding:38px 36px 30px;">
                            @yield('content')
                        </td>
                    </tr>

                    <!-- Footer -->
                    <tr>
                        <td style="padding:24px 30px; background-color:#F8FAFD; border-top:1px solid #E8EDF4; text-align:center;">
                            <p style="margin:0 0 8px; color:#64748B; font-size:12px; line-height:19px;">
                                You're receiving this email because an action was requested on your Educational Platform account.
                            </p>

                            <p style="margin:0 0 8px; color:#64748B; font-size:12px;">
                                © {{ date('Y') }} {{ config('app.name', 'Educational Platform') }}. All rights reserved.
                            </p>

                            <p style="margin:0; color:#94A3B8; font-size:11px;">
                                A better way to prepare, learn and succeed.
                            </p>
                        </td>
                    </tr>

                </table>

                <p style="max-width:560px; margin:18px auto 0; color:#94A3B8; font-size:11px; line-height:17px; text-align:center;">
                    Please do not reply directly to this automated email.
                </p>

            </td>
        </tr>
    </table>

</body>
</html>
