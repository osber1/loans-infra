<#ftl output_format="plainText">
Hi<#if user.firstName?has_content> ${user.firstName}</#if>,

Someone asked to reset the password of your account. If it was you, open the link below to choose a new one:

${link}

The link works for ${linkExpirationFormatter(linkExpiration)}.

Didn't ask for this? You can ignore this email and your password will stay the same.
