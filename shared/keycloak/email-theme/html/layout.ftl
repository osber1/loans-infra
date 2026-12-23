<#macro email title preheader button footer>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta name="color-scheme" content="light">
    <meta name="supported-color-schemes" content="light">
    <title>${title}</title>
</head>
<body style="margin:0;padding:0;background-color:#f1f4f9">
<div style="display:none;max-height:0;overflow:hidden;opacity:0;font-size:1px;line-height:1px;color:#f1f4f9">
    ${preheader}
</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="#f1f4f9"
       style="width:100%;background-color:#f1f4f9;font-family:-apple-system,'Segoe UI',Roboto,Helvetica,Arial,sans-serif">
    <tr>
        <td align="center" style="padding:40px 16px">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0"
                   style="width:100%;max-width:520px">
                <tr>
                    <td style="padding:0 4px 20px;font-size:20px;line-height:28px;font-weight:700;color:#14213d">
                        Loans
                    </td>
                </tr>
                <tr>
                    <td bgcolor="#ffffff"
                        style="padding:40px 32px;background-color:#ffffff;border:1px solid #dfe5ee;border-radius:12px">
                        <h1 style="margin:0 0 24px;font-size:26px;line-height:34px;font-weight:700;color:#14213d">
                            ${title}
                        </h1>
                        <p style="margin:0 0 12px;font-size:16px;line-height:26px;color:#3d4a60;word-break:break-word">
                            Hi<#if user.firstName?has_content> ${user.firstName}</#if>,
                        </p>
                        <p style="margin:0 0 28px;font-size:16px;line-height:26px;color:#3d4a60">
                            <#nested> The link works for ${linkExpirationFormatter(linkExpiration)}.
                        </p>
                        <table role="presentation" cellpadding="0" cellspacing="0" border="0">
                            <tr>
                                <td align="center" bgcolor="#1f5eff" style="background-color:#1f5eff;border-radius:8px">
                                    <a href="${link}"
                                       style="display:inline-block;padding:14px 28px;border:1px solid #1f5eff;border-radius:8px;font-size:16px;line-height:20px;font-weight:600;color:#ffffff;text-decoration:none">${button}</a>
                                </td>
                            </tr>
                        </table>
                        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0"
                               style="width:100%;margin-top:32px">
                            <tr>
                                <td style="padding-top:24px;border-top:1px solid #dfe5ee;font-size:14px;line-height:22px;color:#5b687d">
                                    Button not working? Copy this link into your browser:<br>
                                    <a href="${link}"
                                       style="color:#1f5eff;text-decoration:underline;word-break:break-all">${link}</a>
                                </td>
                            </tr>
                        </table>
                    </td>
                </tr>
                <tr>
                    <td style="padding:20px 4px 0;font-size:13px;line-height:20px;color:#5b687d">
                        ${footer}
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>
</#macro>
