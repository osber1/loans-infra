<#ftl output_format="plainText">
Hi<#if user.firstName?has_content> ${user.firstName}</#if>,

Your account is active. Open the link below to choose a password, and you can log in:

${link}

The link works for ${linkExpirationFormatter(linkExpiration)}.

Didn't expect this email? You can ignore it and nothing will change.
