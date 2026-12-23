<#import "layout.ftl" as layout>
<@layout.email title=msg("executeActionsSubject") preheader="Choose a password to log in to your account."
    button="Choose password" footer="Didn't expect this email? You can ignore it and nothing will change.">
Your account is active. Choose a password and you can log in.
</@layout.email>
