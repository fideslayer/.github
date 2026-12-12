# Organization configuration

Internal organization configuration and shared templates.

## Validate issue forms locally

Run the same validation and regression suite used by CI before changing an
issue-form template or its validator:

```sh
ruby scripts/validate_issue_forms.rb
ruby scripts/test_validate_issue_forms.rb
```

After cloning, run `scripts/setup.sh` once to turn on the pre-push gate.
