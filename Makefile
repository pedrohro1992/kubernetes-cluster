AWS_TARGETS := start stop status ssh configure cost sync tunnel health snapshot snapshots
.PHONY: $(addprefix aws-,$(AWS_TARGETS))
$(addprefix aws-,$(AWS_TARGETS)):
	@bash infrastructure/aws/lab.sh $(@:aws-%=%)

.PHONY: aws-unseal
aws-unseal:
	@bash infrastructure/aws/unseal.sh
