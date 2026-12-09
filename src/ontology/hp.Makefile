## Customize Makefile settings for hp
## 
## If you need to customize your Makefile, make
## changes here rather than in the main Makefile

#hp.owl: $(SRC) $(OTHER_SRC)
#	$(ROBOT) remove --input $< --select imports \
#	         merge  $(patsubst %, -i %, $(IMPORT_OWL_FILES))  \
#	         annotate --version-iri $(ONTBASE)/releases/$(TODAY)/$@ --output $@

#hp.obo: $(SRC)
#	$(ROBOT) remove --trim false --input $< --select imports \
#	         convert --check false -f obo $(OBO_FORMAT_OPTIONS) -o $@.tmp.obo && grep -v ^owl-axioms $@.tmp.obo > $@ 
#	#perl ../scripts/obo-filter-tags.pl -t intersection_of -t id -t name $@ | perl ../scripts/obo-grep.pl -r intersection_of - | grep -v ^owl-axioms > $@.tmp && mv $@.tmp $@

	#owltools $< --make-subset-by-properties -o -f obo $@.tmp && grep -v ^remark: $@.tmp > $@

#hp.owl: build/hp.owl
#	cp -p $< $@

#subsets:
#	mkdir $@

#all-subsets: build/hp.owl subsets
#	mkdir -p subsets && cp -p build/subsets/* subsets/

#catalog-v001.xml: default-catalog.xml
#	cp $< $@

# Note: we currently use no-reasoner for now, until we can trust all inferences
#build/hp-simple.obo: hp-edit.owl
#	ontology-release-runner --catalog-xml catalog-v001.xml $(OORT_ARGS) --ignoreLock --skip-release-folder --outdir build --simple --allow-overwrite --no-reasoner $<

#build/hp.owl: build/hp-simple.obo
# TODO: once equivalence have been sorted, remove --allowEquivalencies
#hp-inferred.obo: hp-inferred.owl
#	owltools $< -o -f obo $@.tmp && grep -v ^owl-axioms $@.tmp > $@

#hp-inferred.owl: hp-edit.owl
#	owltools --use-catalog $< --assert-inferred-subclass-axioms --markIsInferred --allowEquivalencies -o $@

# https://github.com/ontodev/robot/issues/91
#robot reason -i $< -r elk relax reduce -o $@

#hp-inferred.obo: hp-edit.owl
#	owltools  --use-catalog $<  --assert-inferred-subclass-axioms --markIsInferred  --reasoner-query -r elk HP_0000001 --make-ontology-from-results hp-inferred -o -f obo $@.tmp --reasoner-dispose && grep -v ^owl-axioms $@.tmp > $@

# Create a read-only OBO subset with logical defs
#hp-edit.obo: hp-edit.owl
#	owltools --use-catalog $< --add-obo-shorthand-to-properties -o -f obo $@

#subsets/hp-ldefs.obo: hp-edit.obo
#	obo-filter-tags.pl -t intersection_of -t id -t name $< | obo-grep.pl -r intersection_of - | grep -v ^owl-axioms > $@

reports/%-obo-report.tsv: %.owl
	$(ROBOT) report -i $< --profile qc-profile.txt --fail-on $(REPORT_FAIL_ON) -o $@

test.owl: $(SRC)
	$(ROBOT) query --use-graphs true -f csv -i $< --query ../sparql/hp_terms.sparql tmp/ontologyterms-test.txt && \
	$(ROBOT) remove --input $< --select imports \
		merge  $(patsubst %, -i %, $(OTHER_SRC))  \
		remove --axioms equivalent \
		relax \
		reduce -r ELK \
		filter --select ontology --term-file tmp/ontologyterms-test.txt --trim false \
		annotate --ontology-iri $(ONTBASE)/$@ --version-iri $(ONTBASE)/releases/$(TODAY)/$@ --output $@.tmp.owl && mv $@.tmp.owl $@

test_obo: test.owl
	$(ROBOT) annotate --input $< --ontology-iri $(URIBASE)/$@ --version-iri $(ONTBASE)/releases/$(TODAY) \
		convert --check false -f obo $(OBO_FORMAT_OPTIONS) -o test.tmp.obo && grep -v ^owl-axioms test.tmp.obo > hp.obo && rm test.tmp.obo

# Tests that the full hp.owl including imports is logically consistent
consistency:
	$(ROBOT) merge --input $(SRC) -I http://purl.obolibrary.org/obo/ro.owl reason --reasoner ELK --output test.owl && rm test.owl && echo "Success"

fastobo: hp.obo
	fastobo-validator $<

# Tests that the EDIT file does not have any non-asserted equivalent classes
noequivalents:
	$(ROBOT) reason --input $(SRC) remove --select imports reason --reasoner ELK --equivalent-classes-allowed asserted-only --output test.owl && rm test.owl && echo "Success"

# Tests that no string in the EDIT file contains a line break (odd number of unescaped quotes on a line)
.PHONY: no_line_breaks
no_line_breaks: $(SRC)
	awk '!/^# / {line = $$0; gsub(/\\./, "", line); if (gsub(/"/, "", line) % 2 || /\r/) {match($$0, /HP_[0-9]+/); print FILENAME ":" FNR ": " (RSTART ? substr($$0, RSTART, RLENGTH) : substr($$0, 1, 100)); bad = 1}} END {if (bad) print "found line breaks in ontology. remove those!"; exit bad}' $<

test: no_line_breaks sparql_test test_obo hp_error consistency noequivalents fastobo

hp_labels.csv: $(SRC)
	robot query --use-graphs true -f csv -i $(SRC) --query ../sparql/term_table.sparql $@

$(PATTERNDIR)/dosdp-patterns: .FORCE
	echo "skipping pattern updates."

hp_report: $(SRC)
	$(ROBOT) report -i $< --profile qc-profile.txt --fail-on none -o hp_report

hp_error: hp_report
	grep '^ERROR' hp_report && exit -1 || echo "No errors"

hp_foreign_obsoletes.csv: $(SRC)
	robot query --use-graphs true -f csv -i $(SRC) --query ../sparql/hp_foreign_obsolete.sparql $@

remove_foreign_declarations: $(SRC)
	sed -i '/^Declaration[(][^A][a-zA-Z]*[(][<]http[:][/][/]purl[.]obolibrary[.]org[/]obo[/][^H]/d' $(SRC)
	sed -i '/^Declaration[(][^A][a-zA-Z]*[(][<]http[:][/][/]purl[.]obolibrary[.]org[/]obo[/]H[^P]/d' $(SRC)
	sed -i '/^Declaration[(][^A][a-zA-Z]*[(][<]http[:][/][/]purl[.]obolibrary[.]org[/]obo[/]HP[^_]/d' $(SRC)
	sed -i '/^Declaration[(][^A][a-zA-Z]*[(][<]http[:][/][/][^p]/d' $(SRC)
	sed -i '/^Declaration[(][^A][a-zA-Z]*[(][<]http[:][/][/]purl[.]obolibrary[.]org[/]obo[/]hp[/]patterns[/]definitions[.]owl[>][)]/d' $(SRC)

# Remove synonyms whose value is identical to the term's primary label (incl. any
# axiom-annotated ones). See ../sparql/remove-synonyms-equal-to-label.ru.
.PHONY: remove_redundant_synonyms
remove_redundant_synonyms: $(SRC)
	$(ROBOT) query --input $(SRC) --update ../sparql/remove-synonyms-equal-to-label.ru \
		convert --format ofn --output $(SRC).tmp.owl
	# robot's functional-syntax writer may expand the dc/dcterms/obda CURIEs that $(SRC)
	# uses to full IRIs *and* drop their Prefix declarations, which would bury the change in
	# ~31k lines of prefix churn (and leave the CURIEs undeclared). Collapse the IRIs back to
	# CURIEs and re-add any dropped Prefix declaration in its original header position, so the
	# diff is only the removed synonyms. All steps are idempotent (no-ops on a clean run).
	sed -i -E 's|<http://purl.org/dc/terms/([A-Za-z0-9_]+)>|dcterms:\1|g; s|<http://purl.org/dc/elements/1.1/([A-Za-z0-9_]+)>|dc:\1|g; s|<https://w3id.org/obda/vocabulary#([A-Za-z0-9_]+)>|obda:\1|g' $(SRC).tmp.owl
	grep -q '^Prefix(dc:=' $(SRC).tmp.owl || sed -i '/^Prefix(:=/a Prefix(dc:=<http://purl.org/dc/elements/1.1/>)' $(SRC).tmp.owl
	grep -q '^Prefix(obda:=' $(SRC).tmp.owl || sed -i '/^Prefix(xsd:=/a Prefix(obda:=<https://w3id.org/obda/vocabulary#>)' $(SRC).tmp.owl
	grep -q '^Prefix(dcterms:=' $(SRC).tmp.owl || sed -i '/^Prefix(rdfs:=/a Prefix(dcterms:=<http://purl.org/dc/terms/>)' $(SRC).tmp.owl
	mv $(SRC).tmp.owl $(SRC)

#imports/%_import.owl: mirror/%.owl imports/%_terms_combined.txt hp_foreign_obsoletes.csv
#	@if [ $(IMP) = true ]; then $(ROBOT) extract -i $< -T imports/$*_terms_combined.txt --method BOT \
#		remove --term-file hp_foreign_obsoletes.csv --trim false \ 
#		annotate --ontology-iri $(ONTBASE)/$@ --version-iri $(ONTBASE)/releases/$(TODAY)/$@ --output $@.tmp.owl && mv $@.tmp.owl $@; fi
#.PRECIOUS: imports/%_import.owl

remove_test:
	$(ROBOT) remove -i ../../hp.owl --term-file hp_foreign_obsoletes.csv --preserve-structure true -o ../../hp.owl
# hp_error: hp_report
#	ERR := $(shell grep '^ERROR' hp_report)
#	$(shell echo $(ERR))
#	ifneq ($(ERR),)
#		$(error $(ERR))
#	endif

annotation_types.txt: $(SRC)
	$(ROBOT) query --use-graphs false -f csv -i $< --query ../sparql/hp_terms_annotations.sparql $@
	python3 ../scripts/count_annotation_properties.py $@ $@

reports/hp_xrefs.csv: $(SRC)
	$(ROBOT) query --use-graphs false -f csv -i $< --query ../sparql/xrefs.sparql $@.tmp
	sort -t"," -k 2 $@.tmp > $@
	rm $@.tmp
	
##################################
###### SKIP DEFAULTS #############
##################################

# We overwrite the .owl release to be, for now, a simple merged version of the editors file.
$(ONT).owl: $(SRC)
	$(ROBOT) merge --input $< \
		annotate --ontology-iri $(URIBASE)/$@ --version-iri $(ONTBASE)/releases/$(TODAY)/$@ \
		convert -o $@.tmp.owl && mv $@.tmp.owl $@

$(ONT).obo: $(ONT)-simple-non-classified.owl
	$(ROBOT) annotate --input $< --ontology-iri $(URIBASE)/$@ --version-iri $(ONTBASE)/releases/$(TODAY) \
	convert --check false -f obo $(OBO_FORMAT_OPTIONS) -o $@.tmp.obo && grep -v ^owl-axioms $@.tmp.obo > $@ && rm $@.tmp.obo

$(ONT).json: $(ONT)-simple-non-classified.owl
	$(ROBOT) annotate --input $< --ontology-iri $(URIBASE)/$@ $(ANNOTATE_ONTOLOGY_VERSION) \
		convert --check false -f json -o $@.tmp.json &&\
		mv $@.tmp.json $@

#mirror/pr.owl: mirror/pr.trigger
#	echo "PRO MIRROR currently skipped!"
#.PRECIOUS: mirror/pr.owl

#imports/pr_import.owl: mirror/pr.owl imports/pr_terms_combined.txt
#	echo "PRO IMPORT currently skipped!"
#.PRECIOUS: imports/pr_import.owl

# Overwriting this goal to avoid important behavioral phenotypes
mirror-nbo: | $(TMPDIR)
	curl -L $(OBOBASE)/nbo/nbo-base.owl --create-dirs -o $(TMPDIR)/nbo-download.owl --retry 4 --max-time 400 && \
	$(ROBOT) merge -i $(TMPDIR)/nbo-download.owl remove --term NBO:0000243 --select "self descendants" convert -o $(TMPDIR)/$@.owl

imports/nbo_import.owl: mirror/nbo.owl imports/nbo_terms_combined.txt
	if [ $(IMP) = true ]; then $(ROBOT) extract -i mirror/nbo.owl -T imports/nbo_terms_combined.txt --force true --method BOT \
		query --update ../sparql/inject-subset-declaration.ru \
		query --query ../sparql/classes-without-labels.sparql tmp/classes-without-labels.txt \
		remove -T tmp/classes-without-labels.txt \
		remove --term NBO:0000012 --select "self descendants" \
		annotate --ontology-iri $(ONTBASE)/$@ $(ANNOTATE_ONTOLOGY_VERSION) --output $@.tmp.owl && mv $@.tmp.owl $@; fi
.PRECIOUS: imports/nbo_import.owl

#######################################################
##### Code for removing patternised classes ###########
#######################################################

patternised_classes.txt: ../patterns/definitions.owl .FORCE
	$(ROBOT) query -f csv -i ../patterns/definitions.owl --query ../sparql/$(ONT)_terms.sparql $@
	sed -i 's/http[:][/][/]purl.obolibrary.org[/]obo[/]//g' $@
	sed -i '/^[^H]/d' $@
	truncate -s -1 $@

# make sure no empty lines pin 
remove_patternised_classes: $(SRC) patternised_classes.txt
	sed -i -r "/^EquivalentClasses[(][<]http[:][/][/]purl[.]obolibrary[.]org[/]obo[/]($(shell cat patternised_classes.txt | tr -d '\r' | tr '\n' '-' | sed -r 's/[-]+/\|/g' ))/d" $<

tmp/eqs.ofn: ../patterns/definitions.owl
	$(ROBOT) filter -i ../patterns/definitions.owl --axioms equivalent -o $@
	sed -i '/^Declaration/d' $@

migrate_definitions_to_edit: $(SRC) tmp/eqs.ofn
	echo "Not regenerating definitions.owl.. Is it up to date?"
	$(ROBOT) merge -i hp-edit.owl -i tmp/eqs.ofn --collapse-import-closure false -o hp-edit.ofn && mv hp-edit.ofn hp-edit.owl
	#$(ROBOT) remove -i ../patterns/definitions.owl -o ../patterns/definitions.owl

tmp/hp_pattern_subclasses.owl: $(SRC)
	$(ROBOT) merge -i $(SRC) reason --reasoner ELK reduce --reasoner ELK filter -T patternised_classes.txt --select "self parents" --trim true remove -T patternised_classes.txt --select complement --select "self parents" --trim false -o $@

migrate_subsumptions_to_edit: #$(SRC) tmp/hp_pattern_subclasses.owl
	$(ROBOT) merge -i $(SRC) -i tmp/hp_pattern_subclasses.owl --collapse-import-closure false -o hp-edit.ofn # && mv hp-edit.ofn hp-edit.owl

diff_migration:
	$(ROBOT) diff --left $(SRC) --right main-hp-edit.owl -f markdown -o $@.md

#######################################################
##### EQ normalisation pipeline #######################
#######################################################

#### How to use this pipeline #####
# 1. Update NORM_PATTERN_URL to contain a wide table with all phenotypes, and a single 'pattern' column with the names of the target pattern.
# 2. Update `NORM_PATTERNS` to list all patterns you would like to process
# 3. If necessary, run `cp_patterns_for_hpo` to ensure you have all the HPO specific patterns in the patterns directory. Modify the patterns in necessary, e.g. Uppercasing labels, adding synonym patterns.
# 4. Run `sh run.sh make hpo_phenotype_pipeline -B`. This will 
#        1. update the ontology with the new labels, EQs and definitions
#        2. create a diff (reports/hp_chemical_phenotype_diff.md) you can paste on any pull request for easier review
#        3. 
# Sheet: https://docs.google.com/spreadsheets/d/1TwsHHrEDM8cTDZ6meFBgIbeeyHoumSB4CUyoauUrPSA/edit?gid=215679312#gid=215679312

# Methodologically: Go to "next BATCH" add the some ids from the "Finished processing" sheet; run pipeline

NORM_PATTERN_URL=https://docs.google.com/spreadsheets/d/e/2PACX-1vT597OxlO_uml2xJY6ztzBEOCf1CR6sdZSn9tmyulfHMLHIh7j8HHmfQ0f4aZnoY5bKtMUX3E5JeKOO/pub?gid=719064169&single=true&output=tsv

$(TMPDIR)/normalised_patterns.tsv:
	wget "$(NORM_PATTERN_URL)" -O $@
	#head -2 $@ > $@.tmp && mv $@.tmp $@

MANUAL_CURATION_URL=https://docs.google.com/spreadsheets/d/e/2PACX-1vT597OxlO_uml2xJY6ztzBEOCf1CR6sdZSn9tmyulfHMLHIh7j8HHmfQ0f4aZnoY5bKtMUX3E5JeKOO/pub?gid=1931038653&single=true&output=tsv

$(TMPDIR)/manual_curation.robot.tsv:
	wget "$(MANUAL_CURATION_URL)" -O $@

$(TMPDIR)/norm_patterns/README.md: $(TMPDIR)/normalised_patterns.tsv
	rm -rf $(TMPDIR)/norm_patterns
	mkdir -p $(TMPDIR)/norm_patterns
	python $(SCRIPTSDIR)/split_pattern_table.py $< $(TMPDIR)/norm_patterns
	echo "$(TODAY)" > $@

NORM_PATTERNS=abnormalLevelOfChemicalEntityInBlood \
	abnormallyDecreasedLevelOfChemicalEntityInBlood \
	abnormallyIncreasedLevelOfChemicalEntityInBlood \
	abnormalLevelOfChemicalEntityInUrine \
	abnormallyDecreasedLevelOfChemicalEntityInUrine \
	abnormallyIncreasedLevelOfChemicalEntityInUrine

$(TMPDIR)/norm_patterns.ofn: $(SRC) $(TMPDIR)/norm_patterns/README.md
	touch $(foreach n,$(NORM_PATTERNS), $(TMPDIR)/norm_patterns/$(n).tsv)
	$(DOSDPT) generate --catalog=$(CATALOG) \
    --infile=$(TMPDIR)/norm_patterns --template=$(PATTERNDIR)/dosdp-patterns-hpo/ --batch-patterns="$(NORM_PATTERNS)" \
    --ontology=$< --obo-prefixes=true --outfile=$(TMPDIR)/norm_patterns
	$(ROBOT) merge $(foreach n,$(NORM_PATTERNS), -i $(TMPDIR)/norm_patterns/$(n).ofn) \
		query --update ../sparql/update-chemical-labels.ru -o $@
	sed -i '/^Declaration/d' $@

tmp/chemical_phenotypes.txt: $(TMPDIR)/norm_patterns.ofn
	$(ROBOT) query -i $< --query $(SPARQLDIR)/hp_terms.sparql $@

tmp/chemical_phenotypes_template.txt: $(TMPDIR)/manual_curation.robot.tsv
	cut -f1 $< | grep "HP:" | sed 's|HP:|http://purl.obolibrary.org/obo/HP_|g' > $@

tmp/chemical_phenotypes_incl_properties.txt: tmp/chemical_phenotypes.txt tmp/chemical_phenotypes_template.txt
	cat $^ > $@
	echo "rdfs:label" >> $@
	echo "IAO:0000115" >> $@

NORM_PATTERNS_YAML_HPO=$(foreach n,$(NORM_PATTERNS), $(PATTERNDIR)/dosdp-patterns-hpo/$(n).yaml)

# This is a convenience method to copy all uPheno patterns to the HPO-specific directory 
# So they can be processed by the curator. It should
# only be run manually when needed.
cp_patterns_for_hpo:
	rsync -av --ignore-existing $(foreach n,$(NORM_PATTERNS), $(PATTERNDIR)/dosdp-patterns/$(n).yaml) $(PATTERNDIR)/dosdp-patterns-hpo/

tmp/chemical_old_labels_as_synonyms.owl: $(SRC) tmp/chemical_phenotypes_incl_properties.txt
	$(ROBOT) filter -i $(SRC) -T tmp/chemical_phenotypes.txt --axioms annotation --signature true --trim false --preserve-structure false \
		filter --term rdfs:label --trim false --preserve-structure false \
		query \
			--update ../sparql/add-labels-as-synonyms.ru \
			-o $@

rm_def_chem: tmp/chemical_phenotypes_incl_properties.txt
	cp $(SRC) temp.txt
	grep -E '^http://purl.obolibrary.org/obo/HP_' tmp/chemical_phenotypes_incl_properties.txt | tr -d '\r' | while read id; do \
	  echo "Removing IAO_0000115 and EquivalentClasses for: $$id"; \
	  grep -v "IAO_0000115> <$$id>" temp.txt > temp_filtered.txt && mv temp_filtered.txt temp.txt; \
	  grep -v "^EquivalentClasses(<$$id>" temp.txt > temp_filtered.txt && mv temp_filtered.txt temp.txt; \
	done
	mv temp.txt $(SRC)

remove_umls_xrefs: $(SRC)
	sed -i -E '\%^AnnotationAssertion\(<http://www\.geneontology\.org/formats/oboInOwl#hasDbXref> .*"(UMLS|SNOMEDCT_US|SNOMED_CT):[^"]*"\)%d' $<

hpop: $(SRC) $(TMPDIR)/norm_patterns.ofn tmp/chemical_old_labels_as_synonyms.owl tmp/chemical_phenotypes_incl_properties.txt tmp/chemical_phenotypes.txt $(TMPDIR)/manual_curation.robot.tsv


# This is the main pipeline
.PHONY: hpo_phenotype_pipeline
hpo_phenotype_pipeline: $(SRC) $(TMPDIR)/norm_patterns.ofn tmp/chemical_old_labels_as_synonyms.owl tmp/chemical_phenotypes_incl_properties.txt tmp/chemical_phenotypes.txt $(TMPDIR)/manual_curation.robot.tsv
	# In cases where this is rerun often, it makes sense to simply reset hp-edit.owl to the state on the branch
	git checkout master -- $(SRC) 
	
	# We create a version of hp.obo for the diff later, to monitor the changes
	make hp.obo IMP=false PAT=false MIR=false && mv hp.obo tmp/hp-branch.obo

	# We remove all EQs, labels and definitions from hp-edit.owl
	$(MAKE) rm_def_chem
	$(ROBOT) remove -i $(SRC) -T tmp/chemical_phenotypes_incl_properties.txt --axioms annotation --signature true --trim false --preserve-structure false \
	remove -T tmp/chemical_phenotypes.txt --axioms equivalent --signature true --trim false --preserve-structure false \
	merge -i $(TMPDIR)/norm_patterns.ofn -i tmp/chemical_old_labels_as_synonyms.owl --collapse-import-closure false -o $(SRC).ofn
	
	# NOTE: The reasoner-based re-classification of chemical phenotypes has been dropped.
	# It used to reason over the new EQs, extract a fresh "self parents" subClassOf
	# hierarchy, delete all existing subClassOf axioms for these terms and merge the
	# reasoned ones back in. That step is too flaky (see the spurious relationship churn
	# in the diff) and needs a concerted effort to redo properly. The pipeline now only
	# normalises labels, definitions, EQs and synonyms and applies the manual curation
	# template; the existing subClassOf relationships are left untouched.
	# NB: we generate the manual curation axioms into a separate file and merge them in
	# explicitly. Do NOT collapse this into `... template --merge-after -o $(SRC).ofn`:
	# with an empty template table that emits an empty ontology and wipes $(SRC).ofn.
	$(ROBOT) template -i $(SRC).ofn --template $(TMPDIR)/manual_curation.robot.tsv -o tmp/manual_curation.owl
	$(ROBOT) merge -i $(SRC).ofn -i tmp/manual_curation.owl --collapse-import-closure false -o $(SRC).ofn

	# (I like to work on temporary files instead of the main for no reason.)
	mv $(SRC).ofn $(SRC)
	sed -i 's/ (human)//g' $(SRC)
	# Generate hp.obo again with the changes...
	make hp.obo IMP=false PAT=false MIR=false && mv hp.obo tmp/hp-after.obo
	
	# ... and generate the diff to look at it...
	runoak -i simpleobo:tmp/hp-branch.obo diff -X simpleobo:tmp/hp-after.obo -o reports/hp_chemical_phenotype_diff.md --output-type md
	@echo "$@ pipeline finished!"

# Generate template file seeds

#######################################################
##### British synonyms pipeline #######################
#######################################################

tmp/synonyms.csv: $(SRC)
	$(ROBOT) query -i $< --use-graphs true -f csv --query ../sparql/hp_synonyms.sparql $@

tmp/labels.csv: $(SRC)
	$(ROBOT) query -i $< --use-graphs true -f csv --query ../sparql/hp_labels.sparql $@

SYN_TYPES=hasBroadSynonym hasRelatedSynonym hasExactSynonym hasNarrowSynonym
SYN_TYPE_TEMPLATES=$(patsubst %, tmp/be_syns_%.csv, $(SYN_TYPES))

$(SYN_TYPE_TEMPLATES): tmp/labels.csv tmp/synonyms.csv
	python3 ../scripts/compute_british_synonyms.py tmp/labels.csv tmp/synonyms.csv hpo_british_english_dictionary.csv tmp/

tmp/british_synonyms.owl: $(SYN_TYPE_TEMPLATES) $(SRC)
	$(ROBOT) merge -i $(SRC) template $(patsubst %, --template %, $(SYN_TYPE_TEMPLATES)) --output $@ && \
	$(ROBOT) annotate --input $@ --ontology-iri $(ONTBASE)/components/$*.owl -o $@

add_british_language_synonyms: $(SRC) tmp/british_synonyms.owl
	$(ROBOT) merge -i hp-edit.owl -i tmp/british_synonyms.owl --collapse-import-closure false -o hp-edit.ofn && mv hp-edit.ofn hp-edit.owl

# This updates all British English in Mondo to American English.
.PHONY: americanize

americanize: $(SRC) hpo_british_english_dictionary.csv
	python ../scripts/americanize.py $^


#########################################################################################################
### Process for merging a large template and remove existing content: ###################################
#########################################################################################################

# 0. Add terms you want to remove stuff from to behaviour_seed.txt (_, not :)
# 0.1. Update remove-subclass-links.ru
# 0.2 Make sure that the tmp/remove_behaviours.ofn: goal removes the right things
# 1. Run `make rm_defs` to get rid of the definition import which does not process correctly
# 2. Run `make db` to get rid of the definition import which does not process correctly
# 3. Run `make re-assemble` to fix the prefixes which were scrambled by the process
# 4. Open hp-edit.owl on protege and safe

template_behaviour_pipeline:
	git checkout master -- hp-edit.owl
	make rm_defs PAT=false -B
	make db PAT=false -B
	make re-assemble PAT=false -B
	make merge_annotation_assertions PAT=false -B
	make reports/hp-edit.owl-obo-report.tsv PAT=false -B
	# make drop_synonyms_wo_support PAT=false -B

tmp/remove_behaviours.ofn:
	# Recipe for doing the manually with grep / easier than trying to use SPARQL or ROBOT
	grep -f behaviour_seed.txt hp-edit.owl > tmp/behaviour
	grep "AnnotationAssertion(rdfs:label" tmp/behaviour > tmp/behaviour_labels || rm -f tmp/behaviour_labels && touch tmp/behaviour_labels
	grep "AnnotationAssertion(rdfs:comment" tmp/behaviour > tmp/behaviour_comment || rm -f tmp/behaviour_comment && touch tmp/behaviour_comment
	grep "IAO_0000115" tmp/behaviour > tmp/behaviour_definitions || rm -f tmp/behaviour_definitions && touch tmp/behaviour_definitions
	echo "Prefix(:=<http://purl.obolibrary.org/obo/hp.owl#>)" > $@
	echo "Prefix(owl:=<http://www.w3.org/2002/07/owl#>)" >> $@
	echo "Prefix(rdf:=<http://www.w3.org/1999/02/22-rdf-syntax-ns#>)" >> $@
	echo "Prefix(xml:=<http://www.w3.org/XML/1998/namespace>)" >> $@
	echo "Prefix(xsd:=<http://www.w3.org/2001/XMLSchema#>)" >> $@
	echo "Prefix(rdfs:=<http://www.w3.org/2000/01/rdf-schema#>)" >> $@
	echo "" >> $@
	echo "Ontology(<http://purl.obolibrary.org/obo/hp/remove_behaviours.owl>" >> $@
	cat tmp/behaviour_definitions tmp/behaviour_comment tmp/behaviour_labels >> $@
	echo ")" >> $@

tmp/merge.ofn: tmp/merge.tsv
	$(ROBOT) template -i hp-edit.owl --template tmp/merge.tsv -o $@

rm_defs:
	grep -v "http://purl.obolibrary.org/obo/hp/patterns/definitions.owl" hp-edit.owl > tmp/rm && mv tmp/rm hp-edit.owl

db: hp-edit.owl tmp/merge.ofn tmp/remove_behaviours.ofn
	$(ROBOT) merge -i hp-edit.owl --collapse-import-closure false \
		unmerge -i tmp/remove_behaviours.ofn \
		query --update ../sparql/remove-subclass-links.ru \
		merge -i tmp/merge.ofn --collapse-import-closure false \
		-o hp-edit.ofn && mv hp-edit.ofn hp-edit.owl

re-assemble:
	grep -v "^Prefix[(]" hp-edit.owl | grep -v "^Ontology[(]" > tmp/hp
	echo "Prefix(:=<http://purl.obolibrary.org/obo/hp.owl/>)" > hp-edit.owl 
	echo "Prefix(dc:=<http://purl.org/dc/elements/1.1/>)" >> hp-edit.owl
	echo "Prefix(owl:=<http://www.w3.org/2002/07/owl#>)" >> hp-edit.owl
	echo "Prefix(rdf:=<http://www.w3.org/1999/02/22-rdf-syntax-ns#>)" >> hp-edit.owl
	echo "Prefix(xml:=<http://www.w3.org/XML/1998/namespace>)" >> hp-edit.owl
	echo "Prefix(xsd:=<http://www.w3.org/2001/XMLSchema#>)" >> hp-edit.owl
	echo "Prefix(obda:=<https://w3id.org/obda/vocabulary#>)" >> hp-edit.owl
	echo "Prefix(rdfs:=<http://www.w3.org/2000/01/rdf-schema#>)" >> hp-edit.owl
	echo "Prefix(dcterms:=<http://purl.org/dc/terms/>)" >> hp-edit.owl
	echo "" >> hp-edit.owl

	echo "Ontology(<http://purl.obolibrary.org/obo/hp.owl>" >> hp-edit.owl
	echo "Import(<http://purl.obolibrary.org/obo/hp/patterns/definitions.owl>)" >> hp-edit.owl
	cat tmp/hp >> hp-edit.owl

prepare_release: $(REPORTDIR)/upheno-relations.csv

$(REPORTDIR)/upheno-relations.csv: $(SRC)
	$(ROBOT) merge -i $(SRC) \
		upheno:extract-upheno-relations \
			--root-phenotype HP:0000118 \
			--relation UPHENO:0000003 --relation UPHENO:0000001 \
		query --query ../sparql/upheno_fillers.sparql $@

#drop_synonyms_wo_support:
#	# Remove the remaining exactMatches
#	grep -f behaviour_seed.txt hp-edit.owl | grep "AnnotationAssertion.*hasExactSynonym.*" | grep -v ORCID > tmp/behaviour_exact2
#	grep -v -x -f tmp/behaviour_exact2 hp-edit.owl > tmp/RMEXACT
#	mv tmp/RMEXACT hp-edit.owl

#######################################################
##### Convert input ontology HPO NTR TSV format #######
#######################################################

INPUT=../../scratch/HPOSeizures_OWL_v11_20191205.owl

reports/%.tsv: $(INPUT)
	$(ROBOT) query -i $< --use-graphs true -f tsv --query ../sparql/$*.sparql $@

tmp/%.csv: $(INPUT)
	$(ROBOT) query -i $< --use-graphs true -f csv --query ../sparql/$*.sparql $@

tmp/ntr_tsv.tsv: tmp/terms_annotations.csv tmp/terms_children.csv tmp/terms_siblings.csv tmp/terms_parents.csv
	python3 ../scripts/ntr_tsv.py tmp/terms_annotations.csv tmp/terms_children.csv tmp/terms_parents.csv tmp/terms_siblings.csv ../scripts/hpo_field_mappings.yaml $@

#######################################################
##### Generate a nicely readable diff for HPO   #######
#######################################################

# This pipeline generates @drseb nice diff as part of the release process.

# This is the version of the HPODIFF
HPODIFFVERSION=0.0.1
HPODIFFJAR=../scripts/hpodiff.jar

hpo_jar: .FORCE
	wget https://github.com/Phenomics/ontodiff/releases/download/$(HPODIFFVERSION)/hpodiff.jar -O $(HPODIFFJAR)

# The new version is the version that was just created by the release

#HPO_NEW_DIFF=http://purl.obolibrary.org/obo/hp/releases/2022-12-15/hp.obo
HPO_OLD_DIFF=http://purl.obolibrary.org/obo/hp.obo

tmp/$(ONT).obo.new:
	cp ../../$(ONT).obo $@

#tmp/$(ONT).obo.new:
#	wget "$(HPO_NEW_DIFF)" -O $@

# The old version is the version that is currently published
tmp/$(ONT).obo.old: .FORCE
	wget "$(HPO_OLD_DIFF)" -O $@

# As said before, we create this dummy file (reports/hpo_nice_diff.md) that will
# simply list all previously created reports that are copied into the reports folder
hpo_diff: hpo_jar tmp/$(ONT).obo.new tmp/$(ONT).obo.old
	echo "Using version $(HPODIFFVERSION) of the HPO Nice Diff Tool (@drseb)."
	java -jar $(HPODIFFJAR) tmp/$(ONT).obo.new tmp/$(ONT).obo.old
	cp tmp/hpodiff*.xlsx reports

# The diff between the previously published release (tmp/hp.obo.old) and this release,
# attached to the GitHub release as an asset.
HPODIFF_OLD_VERSION=$(shell grep -m1 '^data-version' tmp/$(ONT).obo.old 2>/dev/null | sed 's|.*/||')
HPODIFF_RELEASE_ASSET=reports/hpodiff_$(ONT)_$(HPODIFF_OLD_VERSION)_to_$(ONT)_$(VERSION).xlsx

##################
### KGCL Diff ####
##################

KGCL_ONTOLOGY=hp-base.obo

upgrade_oak:
	pip install -U oaklib

prepare_release: kgcl-diff

.PHONY: kgcl-diff
kgcl-diff: kgcl-diff-release-base

.PHONY: kgcl-diff-release-base
kgcl-diff-release-base: reports/difference_release_base.yaml \
						reports/difference_release_base.tsv \
						reports/difference_release_base.md

tmp/hp-released.obo:
	wget http://purl.obolibrary.org/obo/hp.obo -O tmp/hp-released.obo

reports/difference_release_base.md: tmp/hp-released.obo $(KGCL_ONTOLOGY)
	runoak -i simpleobo:tmp/hp-released.obo diff -X simpleobo:$(KGCL_ONTOLOGY) -o $@ --output-type md

reports/difference_release_base.tsv: tmp/hp-released.obo $(KGCL_ONTOLOGY)
	runoak -i simpleobo:tmp/hp-released.obo diff -X simpleobo:$(KGCL_ONTOLOGY) \
	-o $@ --output-type csv --statistics --group-by-property oio:hasOBONamespace

reports/difference_release_base.txt: tmp/hp-released.obo $(KGCL_ONTOLOGY)
	runoak -i simpleobo:tmp/hp-released.obo diff -X simpleobo:$(KGCL_ONTOLOGY) -o $@ --output-type kgcl

reports/difference_release_base.yaml: tmp/hp-released.obo $(KGCL_ONTOLOGY)
	runoak -i simpleobo:tmp/hp-released.obo diff -X simpleobo:$(KGCL_ONTOLOGY) -o $@ --output-type yaml

########################
### DOSDP workflows ####
########################

tmp/patternised_classes.txt: patternised_classes.txt
	cp $< $@
	sed -i 's/[_]/:/g' $@
	echo '' >> $@
	echo 'http://www.geneontology.org/formats/oboInOwl#hasExactSynonym' >> $@
	echo 'http://purl.obolibrary.org/obo/IAO_0000115' >> $@
	echo 'rdfs:label' >> $@

reports/hpo_dosdp_table.csv: tmp/hp-build.owl tmp/patternised_classes.txt
	$(ROBOT) merge -i $< filter -T tmp/patternised_classes.txt --signature true --preserve-structure false query --use-graphs true -f csv --query ../sparql/hp_term_table.sparql $@

# This goal is needed for the `dosdp-matches-matches` pipeline. 
# The pipeline, right now, only creates a report if there are matches.
# TODO: Make the pipeline create a report for classes where there are no matches.
tmp/hp-edit-merged-reasoned.owl: $(SRC)
	$(ROBOT) merge -i $< reason -o $@	


imports/ncit_import.owl: mirror/ncit.owl imports/ncit_terms_combined.txt
	if [ $(IMP) = true ]; then $(ROBOT) extract -i $< -T imports/ncit_terms_combined.txt --force true --method BOT \
		remove --base-iri $(URIBASE)/NCIT_ --axioms external --preserve-structure false --trim false \
		query --update ../sparql/inject-subset-declaration.ru \
		remove -T imports/ncit_terms_combined.txt --select complement --select "classes individuals" \
		remove --term rdfs:seeAlso --term rdfs:comment --select "annotation-properties" \
		annotate --ontology-iri $(ONTBASE)/$@ --version-iri $(ONTBASE)/releases/$(TODAY)/$@ --output $@.tmp.owl && mv $@.tmp.owl $@; fi

.PRECIOUS: imports/ncit_import.owl

#$(TMPDIR)/maxo.owl: | $(TMPDIR)
#	if [ $(MIR) = true ] && [ $(IMP) = true ]; then curl -L $(OBOBASE)/maxo.owl --create-dirs -o $(MIRRORDIR)/maxo.owl --retry 4 --max-time 200 &&\
#		$(ROBOT) convert -i $(MIRRORDIR)/maxo.owl -o $@.tmp.owl &&\
#		mv $@.tmp.owl $@; fi


#$(MIRRORDIR)/maxo.owl: $(TMPDIR)/maxo.owl imports/maxo_terms_combined.txt
#	if [ $(IMP) = true ]; then $(ROBOT) extract -i $< -T imports/maxo_terms_combined.txt --force true --method TOP \
#		query --update ../sparql/inject-subset-declaration.ru \
#		filter -T imports/maxo_terms.txt --select "annotations self descendants" --signature true \
#		remove --term rdfs:seeAlso --term rdfs:comment --select "annotation-properties" \
#		annotate --ontology-iri $(ONTBASE)/$@ --version-iri $(ONTBASE)/releases/$(TODAY)/$@ --output $@.tmp.owl && mv $@.tmp.owl $@; fi
#.PRECIOUS: $(MIRRORDIR)/maxo.owl

reports/calcified-phenotypes.tsv: $(SRC)
	$(ROBOT) query -f csv -i $< --query ../sparql/calcified-phenotypes.sparql $@
	
reports/layperson-synonyms.tsv: $(SRC)
	$(ROBOT) query -f csv -i $< --query ../sparql/layperson-synonyms.sparql $@

reports/count-phenotypes.tsv: $(SRC)
	$(ROBOT) query -f csv -i $< --query ../sparql/count-phenotypes.sparql $@

tmp/hp-inferred.owl: $(SRC)
	$(ROBOT) query -i hp-edit.owl --update ../sparql/add-subclass-asserted.ru \
		reason -a true reduce -o $@

reports/inferred-phenotype-classification.tsv: tmp/hp-inferred.owl
	$(ROBOT) query -f tsv -i $< --query ../sparql/hpo-subclass-relationships.sparql $@


reports/count-all.tsv: $(SRC)
	$(ROBOT) query -f csv -i $< --query ../sparql/count-all.sparql $@

reports/count-synonyms.tsv: $(SRC)
	$(ROBOT) query -f csv -i $< --query ../sparql/count-synonyms.sparql $@


counts: reports/count-all.tsv reports/count-phenotypes.tsv reports/count-synonyms.tsv

qc: test hp.owl hp.obo
	sh ../scripts/hp-qc-pipeline.sh ../ontology

iconv:
	iconv -f UTF-8 -t ISO-8859-15 $(SRC) > $(TMPDIR)/converted.txt || (echo "found special characters in ontology. remove those!"; exit 1)

# Merge template workflow
# The template to be merged is expected to be located at 
# the location indicated by the MERGE_TEMPLATE_FILE variable

MERGE_TEMPLATE_FILE=NOFILE
MERGE_TEMPLATE_URL="https://docs.google.com/spreadsheets/d/e/2PACX-1vR99Cz13ykiPwq-WdLjAGsPod6n7daSjyhpJa2FJS5bjEDDBlkjJYGrS2hYckvtGAIO2JzpCYMueuUM/pub?gid=1430967911&single=true&output=tsv"

gram:
	git checkout master -- hp-edit.owl

	# GRAM POSTIVES
	wget "https://docs.google.com/spreadsheets/d/e/2PACX-1vSZZdkwYX_uy_IDvvExlz-DYHCq4D975dd1yCt2tfyugJKT7_V-JqpOP_8q6SuTZvtarDa0Ywov8GCk/pub?gid=0&single=true&output=tsv" -O tmp/template_gram_postives.tsv

	# GRAM NEGATIVES
	wget "https://docs.google.com/spreadsheets/d/e/2PACX-1vSZZdkwYX_uy_IDvvExlz-DYHCq4D975dd1yCt2tfyugJKT7_V-JqpOP_8q6SuTZvtarDa0Ywov8GCk/pub?gid=1483369376&single=true&output=tsv" -O tmp/template_gram_negatives.tsv

	# GRAM NEGATIVE updates
	wget "https://docs.google.com/spreadsheets/d/e/2PACX-1vSZZdkwYX_uy_IDvvExlz-DYHCq4D975dd1yCt2tfyugJKT7_V-JqpOP_8q6SuTZvtarDa0Ywov8GCk/pub?gid=1561428163&single=true&output=tsv" -O tmp/template_gram_negative_updates.tsv

	# Strip the values listed in old_def / old_parents columns of the *_updates.tsv
	# template from hp-edit.owl, so the new values don't collide with the old ones.
	# The script is reusable for any ROBOT update template with old_def/old_parents columns.
	python3 ../scripts/strip_template_old_values.py tmp/template_gram_negative_updates.tsv $(SRC)

	$(ROBOT) template --prefix "orcid: https://orcid.org/" --prefix "ORCID: https://orcid.org/" --prefix "dcterms: http://purl.org/dc/terms/" --merge-before --input $(SRC) \
		--template tmp/template_gram_negatives.tsv \
		--template tmp/template_gram_negative_updates.tsv \
		repair --merge-axiom-annotations true \
		--output $(SRC).ofn && mv $(SRC).ofn $(SRC)

# Source workbook for the per-pathogen infection make goals below.
# Sheets are extracted as TSV via ../scripts/xlsx_to_tsv.py.
INFECTIONS_XLSX=tmp/splitted_infections_sheets.xlsx

download_adam_xlsx:
	wget "https://docs.google.com/spreadsheets/d/e/2PACX-1vSZZdkwYX_uy_IDvvExlz-DYHCq4D975dd1yCt2tfyugJKT7_V-JqpOP_8q6SuTZvtarDa0Ywov8GCk/pub?output=xlsx" -O $(INFECTIONS_XLSX)

fungal:
	make download_adam_xlsx -B
	git checkout master -- hp-edit.owl

	# FUNGAL INFECTIONS
	python3 ../scripts/xlsx_to_tsv.py $(INFECTIONS_XLSX) fungal-infections tmp/template_fungal_infections.tsv

	# FUNGAL updates
	python3 ../scripts/xlsx_to_tsv.py $(INFECTIONS_XLSX) fungal-updates tmp/template_fungal_updates.tsv

	# Strip the values listed in old_def / old_parents columns of the *_updates.tsv
	# template from hp-edit.owl, so the new values don't collide with the old ones.
	python3 ../scripts/strip_template_old_values.py tmp/template_fungal_updates.tsv $(SRC)

	$(ROBOT) template --prefix "orcid: https://orcid.org/" --prefix "ORCID: https://orcid.org/" --prefix "dcterms: http://purl.org/dc/terms/" --merge-before --input $(SRC) \
		--template tmp/template_fungal_infections.tsv \
		--template tmp/template_fungal_updates.tsv \
		repair --merge-axiom-annotations true \
		--output $(SRC).ofn && mv $(SRC).ofn $(SRC)

mycobacteria:
	make download_adam_xlsx -B
	git checkout master -- hp-edit.owl

	# MYCOBACTERIA INFECTIONS
	python3 ../scripts/xlsx_to_tsv.py $(INFECTIONS_XLSX) mycobacteria-infections tmp/template_mycobacteria_infections.tsv

	# MYCOBACTERIA updates
	python3 ../scripts/xlsx_to_tsv.py $(INFECTIONS_XLSX) mycobacteria-updates tmp/template_mycobacteria_updates.tsv

	# Strip the values listed in old_def / old_parents columns of the *_updates.tsv
	# template from hp-edit.owl, so the new values don't collide with the old ones.
	python3 ../scripts/strip_template_old_values.py tmp/template_mycobacteria_updates.tsv $(SRC)

	$(ROBOT) template --prefix "orcid: https://orcid.org/" --prefix "ORCID: https://orcid.org/" --prefix "dcterms: http://purl.org/dc/terms/" --merge-before --input $(SRC) \
		--template tmp/template_mycobacteria_infections.tsv \
		--template tmp/template_mycobacteria_updates.tsv \
		repair --merge-axiom-annotations true \
		--output $(SRC).ofn && mv $(SRC).ofn $(SRC)

parasite:
	make download_adam_xlsx -B
	git checkout master -- hp-edit.owl

	# PARASITE INFECTIONS (no -updates sheet in the workbook)
	python3 ../scripts/xlsx_to_tsv.py $(INFECTIONS_XLSX) parasite-infections tmp/template_parasite_infections.tsv

	$(ROBOT) template --prefix "orcid: https://orcid.org/" --prefix "ORCID: https://orcid.org/" --prefix "dcterms: http://purl.org/dc/terms/" --merge-before --input $(SRC) \
		--template tmp/template_parasite_infections.tsv \
		repair --merge-axiom-annotations true \
		--output $(SRC).ofn && mv $(SRC).ofn $(SRC)

merge_fungal_parasite_myco:
	make download_adam_xlsx -B
	git checkout master -- hp-edit.owl

	# MERGED FUNGAL / PARASITE / MYCOBACTERIA INFECTIONS (no -updates sheet in the workbook)
	python3 ../scripts/xlsx_to_tsv.py $(INFECTIONS_XLSX) merge_fungal_parasite_myco tmp/template_merge_fungal_parasite_myco.tsv

	$(ROBOT) template --prefix "orcid: https://orcid.org/" --prefix "ORCID: https://orcid.org/" --prefix "dcterms: http://purl.org/dc/terms/" --merge-before --input $(SRC) \
		--template tmp/template_merge_fungal_parasite_myco.tsv \
		repair --merge-axiom-annotations true \
		--output $(SRC).ofn && mv $(SRC).ofn $(SRC)

merged:
	make download_adam_xlsx -B
	git checkout master -- hp-edit.owl

	# MERGED INFECTIONS
	python3 ../scripts/xlsx_to_tsv.py $(INFECTIONS_XLSX) merged tmp/template_merged.tsv

	# MERGED updates
	python3 ../scripts/xlsx_to_tsv.py $(INFECTIONS_XLSX) merged_updates tmp/template_merged_updates.tsv

	# For merged_updates: whenever new_def or new_parents has a value, the
	# corresponding old_def / old_parents axioms are stripped from hp-edit.owl
	# first so the new values don't collide on merge. When new_name has a value
	# (label is being changed), the current rdfs:label is captured into a
	# separate synonym template so it can be merged back as an
	# oboInOwl:hasExactSynonym, and the old label is stripped.
	python3 ../scripts/process_merged_updates.py tmp/template_merged_updates.tsv $(SRC) tmp/template_merged_old_label_synonyms.tsv

	$(ROBOT) -vvv template --prefix "orcid: https://orcid.org/" --prefix "ORCID: https://orcid.org/" --prefix "dcterms: http://purl.org/dc/terms/" --merge-before --input $(SRC) \
		--template tmp/template_merged.tsv \
		repair --merge-axiom-annotations true \
		--output $(SRC).ofn && mv $(SRC).ofn $(SRC)

	$(ROBOT) -vvv template --prefix "orcid: https://orcid.org/" --prefix "ORCID: https://orcid.org/" --prefix "dcterms: http://purl.org/dc/terms/" --merge-before --input $(SRC) \
		--template tmp/template_merged_updates.tsv \
		--template tmp/template_merged_old_label_synonyms.tsv \
		repair --merge-axiom-annotations true \
		--output $(SRC).ofn && mv $(SRC).ofn $(SRC)

add_inf_merged:
	make download_adam_xlsx -B
	git checkout add-merged-infections-adam -- hp-edit.owl

	# ADD_INF_MERGED INFECTIONS
	python3 ../scripts/xlsx_to_tsv.py $(INFECTIONS_XLSX) add_inf_merged tmp/template_add_inf_merged.tsv

	# ADD_INF_MERGED updates
	python3 ../scripts/xlsx_to_tsv.py $(INFECTIONS_XLSX) add_inf_merged_updates tmp/template_add_inf_merged_updates.tsv

	# For add_inf_merged_updates: whenever new_def or new_parents has a value, the
	# corresponding old_def / old_parents axioms are stripped from hp-edit.owl
	# first so the new values don't collide on merge. When new_name has a value
	# (label is being changed), the current rdfs:label is captured into a
	# separate synonym template so it can be merged back as an
	# oboInOwl:hasExactSynonym, and the old label is stripped.
	python3 ../scripts/process_merged_updates.py tmp/template_add_inf_merged_updates.tsv $(SRC) tmp/template_add_inf_merged_old_label_synonyms.tsv

	$(ROBOT) -vvv template --prefix "orcid: https://orcid.org/" --prefix "ORCID: https://orcid.org/" --prefix "dcterms: http://purl.org/dc/terms/" --merge-before --input $(SRC) \
		--template tmp/template_add_inf_merged.tsv \
		repair --merge-axiom-annotations true \
		--output $(SRC).ofn && mv $(SRC).ofn $(SRC)

	$(ROBOT) -vvv template --prefix "orcid: https://orcid.org/" --prefix "ORCID: https://orcid.org/" --prefix "dcterms: http://purl.org/dc/terms/" --merge-before --input $(SRC) \
		--template tmp/template_add_inf_merged_updates.tsv \
		--template tmp/template_add_inf_merged_old_label_synonyms.tsv \
		repair --merge-axiom-annotations true \
		--output $(SRC).ofn && mv $(SRC).ofn $(SRC)

sync_google_template:
	wget $(MERGE_TEMPLATE_URL) -O $(MERGE_TEMPLATE_FILE)

merge_template: $(MERGE_TEMPLATE_FILE)
	$(ROBOT) template --prefix "orcid: https://orcid.org/" --prefix "ORCID: https://orcid.org/" --prefix "dcterms: http://purl.org/dc/terms/" --merge-before --input $(SRC) \
 --template $< --output $(SRC).ofn && mv $(SRC).ofn $(SRC)

reset_edit:
	git checkout master -- $(SRC)

PATTERN_calcifiedAnatomicalEntity="https://docs.google.com/spreadsheets/d/e/2PACX-1vSFB67ABDEUTWz-O2px0AdFFcNLEm5DlhKp5_haV3M1F2tgG-VcCHKe67qCOe1vKKa-NAWI9icJCQuO/pub?gid=1882633417&single=true&output=tsv"
PATTERN_calcifiedAnatomicalEntityWithPattern="https://docs.google.com/spreadsheets/d/e/2PACX-1vSFB67ABDEUTWz-O2px0AdFFcNLEm5DlhKp5_haV3M1F2tgG-VcCHKe67qCOe1vKKa-NAWI9icJCQuO/pub?gid=1937862719&single=true&output=tsv"
calcified:
	wget $(PATTERN_calcifiedAnatomicalEntity) -O ../patterns/data/default/calcifiedAnatomicalEntity.tsv
	wget $(PATTERN_calcifiedAnatomicalEntityWithPattern) -O ../patterns/data/default/calcifiedAnatomicalEntityWithCalcificationPattern.tsv

#######################
### HPOA Pipeline #####
#######################

HPOA_DIR=$(TMPDIR)/hpoa
RARE_DISEASE_DIR=$(TMPDIR)/hpo-annotation-data/rare-diseases
HPO_OBO_RELEASED=../../hp.obo

.PHONY: hpoa_clean
hpoa_clean:
	rm -rf $(TMPDIR)/hpo-annotation-data
	rm -rf $(HPOA_DIR) && mkdir $(HPOA_DIR)
	cd $(TMPDIR) && git clone https://github.com/monarch-initiative/hpo-annotation-data.git
	test -f $(TMPDIR)/hpo-annotation-data/README.md

.PHONY: hpoa
hpoa:
	test -f hp.json
	@echo "##### HPOA: COPYING hp.obo and hp.json into HPOA pipeline"
	mkdir -p $(RARE_DISEASE_DIR)/current/data/ && cp hp.json $(RARE_DISEASE_DIR)/current/data/hp.json
	
	@echo "##### HPOA: Running Make pipeline"
	cd $(RARE_DISEASE_DIR)/ \
		&& echo "##### HPOA: Running CURRENT Makefile" \
		&& $(MAKE) -C current
	
	@echo "##### HPOA: COPYING all result files into HPOA results directory"
	mkdir -p $(HPOA_DIR)
	cp $(RARE_DISEASE_DIR)/current/genes_to_phenotype.txt $(HPOA_DIR)
	cp $(RARE_DISEASE_DIR)/current/phenotype_to_genes.txt $(HPOA_DIR)
	cp $(RARE_DISEASE_DIR)/current/genes_to_disease.txt $(HPOA_DIR)
	cp $(RARE_DISEASE_DIR)/current/*.hpoa $(HPOA_DIR)

RELEASE_ASSETS_AFTER_RELEASE=$(foreach n,$(RELEASE_ASSETS), ../../$(n)) $(wildcard $(HPOA_DIR)/*) $(HPODIFF_RELEASE_ASSET)

GHVERSION=v$(VERSION)

.PHONY: public_release
public_release:
	@test $(GHVERSION)
	@test -n "$(HPODIFF_OLD_VERSION)" || (echo "tmp/$(ONT).obo.old missing, run make hpo_diff first" && exit 1)
	@test -f $(HPODIFF_RELEASE_ASSET) || (echo "$(HPODIFF_RELEASE_ASSET) missing, run make hpo_diff first" && exit 1)
	ls -alt $(RELEASE_ASSETS_AFTER_RELEASE)
	gh release create $(GHVERSION) --title "$(VERSION) Release" --draft $(RELEASE_ASSETS_AFTER_RELEASE) --generate-notes


#############################
#### Adopt MP EQs ###########
#############################
MP_URL=http://purl.obolibrary.org/obo/mp.owl

tmp/mp.owl:
	wget $(MP_URL) -O $@

tmp/mp-eqs.owl: tmp/mp.owl
	$(ROBOT) \
		remove --input $< \
			--base-iri http://purl.obolibrary.org/obo/MP_ \
			--axioms external \
			--preserve-structure false --trim false \
		filter --axioms equivalent --preserve-structure false --output $@

ADOPT_EQS_MAPPING_URL="https://docs.google.com/spreadsheets/d/e/2PACX-1vRNkB47Uo12pyBuhr-26ZaPUdPzerwI_ZXAqvqTfHkOXQXFfoL0krA3qXF4sM0Z6cLXwHnPAoKcEWkp/pub?gid=0&single=true&output=tsv"

tmp/rename.tsv:
	wget $(ADOPT_EQS_MAPPING_URL) -O $@

tmp/mp-eqs-hp.owl: tmp/mp-eqs.owl tmp/rename.tsv
	$(ROBOT) rename -i $< --mappings tmp/rename.tsv \
	remove \
		--base-iri http://purl.obolibrary.org/obo/HP_ \
		--axioms external \
		--preserve-structure false --trim false --output $@

migrate_eqs_to_edit: $(SRC) tmp/mp-eqs-hp.owl
	$(ROBOT) merge -i $(SRC) -i tmp/mp-eqs-hp.owl --collapse-import-closure false -o hp-edit.ofn && mv hp-edit.ofn hp-edit.owl


# This method can be used to merge annotation assertions
merge_annotation_assertions: hp-edit.owl
	owltools --use-catalog  hp-edit.owl --merge-axiom-annotations -o -f ofn tmp/NORM && $(ROBOT) convert -i tmp/NORM -o tmp/NORM.ofn && mv tmp/NORM.ofn tmp/NORM
	mv tmp/NORM hp-edit.owl

.PHONY: help
help:
	@echo "$$data"
	echo "Migrating EQs from MP to HP:"
	echo "make ADOPT_EQS_MAPPING_URL=SOMEURL migrate_eqs_to_edit"

###########################################
### Translations, Internationalisation ####
###########################################

# TODO: factor out into babelon toolkit
hp-fr.owl: $(TRANSLATIONSDIR)/hp-fr.babelon.owl hp.owl
	robot merge -i $(TRANSLATIONSDIR)/hp-fr.babelon.owl -i hp.owl \
	query --update ../sparql/rm-original-translation.ru \
	remove --base-iri $(URIBASE)/HP --axioms external --preserve-structure false --trim false \
	annotate --ontology-iri $(ONTBASE)/$@ $(ANNOTATE_ONTOLOGY_VERSION) --output $@
.PRECIOUS: hp-fr.owl

# Only until we can set translation predicates on a translation by translation basis
$(TRANSLATIONSDIR)/hp-cs-preprocessed.babelon.tsv: $(TRANSLATIONS_ONTOLOGY) $(TRANSLATIONSDIR)/hp-cs.babelon.tsv
	$(BABELONPY) prepare-translation $(TRANSLATIONSDIR)/hp-cs.babelon.tsv \
		--oak-adapter $(TRANSLATIONS_ADAPTER) \
		--language-code cs \
		--field rdfs:label --field IAO:0000115 \
		--output-source-changed $(TRANSLATIONSDIR)/hp-cs-changed.babelon.tsv  \
		--output-not-translated $(TRANSLATIONSDIR)/hp-cs-not-translated.babelon.tsv \
		--include-not-translated false \
		--update-translation-status true \
		--drop-unknown-columns true \
		-o $@

.PRECIOUS: babelon_stats
# This goal is used to generate statistics for the babelon translations
babelon_stats:
	babelon -vvv statistics ../translations/hp-all.babelon.tsv

#diff:
#	robot diff --left tmp/int.owl --right hp-international.owl -o intdiff.txt
#	#wget "http://purl.obolibrary.org/obo/hp/hp-international.owl" -O tmp/int.owl

.PHONY: prepare_translations
prepare_translations:
	$(MAKE) IMP=false COMP=false PAT=false MIR=false \
		$(TRANSLATIONSDIR)/hp-all.babelon.tsv $(TRANSLATIONSDIR)/hp-all.babelon.json

$(TRANSLATIONSDIR)/hp-example-not-translated.babelon.tsv: $(TRANSLATIONS_ONTOLOGY)
	$(BABELONPY) prepare-translation \
		--oak-adapter $(TRANSLATIONS_ADAPTER) \
		--language-code example --field rdfs:label \
		--output-not-translated $@ -o $@

prepare_release: $(TRANSLATIONSDIR)/hp-example-not-translated.babelon.tsv

#################
### Mappings ####
#################

$(TMPDIR)/%.db: $(TMPDIR)/%.owl
	@rm -f .template.db
	@rm -f .template.db.tmp
	RUST_BACKTRACE=full semsql make $@ -P config/prefixes.csv
	@rm -f .template.db
	@rm -f .template.db.tmp
.PRECIOUS: $(TMPDIR)/%.db

$(TMPDIR)/hp-%-merged.owl: hp-base.owl tmp/%.owl
	$(ROBOT) merge -i hp-base.owl -i tmp/$*.owl -o $@
.PRECIOUS: $(TMPDIR)/hp-%-merged.owl

../mappings/hp-%.lexmatch.sssom.tsv: $(TMPDIR)/hp-%-merged.db
	runoak -i $< lexmatch -o $@

mappings: 
	$(MAKE_FAST) ../mappings/hp-snomed.lexmatch.sssom.tsv

babelon:
	pip install -U babelon==0.3.4 --break-system-packages

##########################
### Miscellaneous ########
##########################

.PHONY: update-alternative-ids merge-alternative-ids
update-alternative-ids: $(SRC)
	$(ROBOT) query -i $(SRC) -f ttl --query ../sparql/update-alternative-id.ru tmp/alternative_ids.ttl

merge-alternative-ids:
	$(ROBOT) merge -i $(SRC) -i tmp/alternative_ids.ttl --collapse-import-closure false \
		convert -f ofn -o $(SRC)

update-alternative-ids-and-merge:
	$(MAKE) update-alternative-ids
	$(MAKE) merge-alternative-ids