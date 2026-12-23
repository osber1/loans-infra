<#import "layout.ftl" as layout>
<@layout.email title=msg("passwordResetSubject") preheader="Choose a new password for your account."
    button="Reset password" footer="Didn't ask for this? You can ignore this email and your password will stay the same.">
Someone asked to reset the password of your account. If it was you, choose a new one.
</@layout.email>
