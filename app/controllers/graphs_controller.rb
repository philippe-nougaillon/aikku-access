class GraphsController < ApplicationController
  before_action :set_graph, only: %i[ show edit update destroy ]
  before_action :is_user_authorized?
  before_action :set_form_variables, only: %i[ new edit ]

  # GET /graphs or /graphs.json
  def index
    @graphs = current_user.organisation.graphs.ordered
  end

  # GET /graphs/1 or /graphs/1.json
  def show
    @results = []
    @results[0] = Hash.new
    field = @graph.field
    @values = field.values
    if @graph.filter
      @values = @values.where(record_index: @graph.filter.get_filtered_records)
    end
    # Stocke le nombre d'occurence pour chaque valeur
    # TODO: Avec un champ ajouté à graph pour grouper, il faut récupérer les records_index pour dire que tel value va dans tel groupe
    @results[0] = @values.group(:data).order(:data).count(:id)

    if field.Euros? || field.Nombre?
      if !@graph.group
        @results[0] = @values.pluck(:record_index, :data).to_h
      end
      results_humanized = {}
      @results[0].each do |k, v|
        # label = graph.table.values.records_at(k).pluck(:data).first(2)
        results_humanized[k] = v
      end
      @results[0] = results_humanized.sort_by { |key, _| key.to_f }.to_h
    elsif field.Collection?
      results_humanized = {}
      @results[0].each do |k, v|
        results_humanized[field.get_linked_table_record(k)] = v
      end
      @results[0] = results_humanized
    elsif field.Signature?
      results_humanized = {'Pas signé' => 0, 'Signé' => 0}
      @results[0].each do |k, v|
        if k.blank?
          results_humanized['Pas signé'] += v
        else
          results_humanized['Signé'] += v
        end
      end
      @results[0] = results_humanized
    end

    if @graph.sort
      if @graph.desc
        @results[0] = @results[0].sort_by { |_, v| -v }.to_h
      else 
        @results[0] = @results[0].sort_by { |_, v| v }.to_h
      end
    end
  end

  # GET /graphs/new
  def new
    @graph = Graph.new
  end

  # GET /graphs/1/edit
  def edit
  end

  # POST /graphs or /graphs.json
  def create
    ensure_graph_associations_in_organisation!
    @graph = Graph.new(graph_params)
    @graph.organisation_id = current_user.organisation_id

    respond_to do |format|
      if @graph.save
        format.html { redirect_to @graph, notice: t('notice.graph.new') }
        format.json { render :show, status: :created, location: @graph }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @graph.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /graphs/1 or /graphs/1.json
  def update
    ensure_graph_associations_in_organisation!
    respond_to do |format|
      if @graph.update(graph_params)
        format.html { redirect_to @graph, notice: t('notice.graph.updated') }
        format.json { render :show, status: :ok, location: @graph }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @graph.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /graphs/1 or /graphs/1.json
  def destroy
    @graph.destroy!

    respond_to do |format|
      format.html { redirect_to graphs_path, status: :see_other, notice: t('notice.graph.destroyed') }
      format.json { head :no_content }
    end
  end

  def update_filters
    field = current_user.organisation.fields.find_by(id: params[:field_id])
    @filters = field ? Filter.where(table_id: field.table_id) : Filter.none
    render partial: 'filters_options', locals: { filters: @filters }
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_graph
      @graph = Graph.find_by(slug: params[:id])
    end

    def set_form_variables
      @tables = current_user.tables
      @fields = current_user.fields
      @filters = current_user.filters
      @types = ['bar','line','pie','scatter', 'doughnut','polarArea', 'radar'] # bubble / mixed pas implémentés
    end

    # Only allow a list of trusted parameters through.
    def graph_params
      params.require(:graph).permit(:field_id, :filter_id, :name, :chart_type, :sort, :desc, :group, :visibility, :poids)
    end

    def is_user_authorized?
      authorize @graph ? @graph : Graph
    end

    def ensure_graph_associations_in_organisation!
      permitted = graph_params
      if permitted[:field_id].present? && !current_user.organisation.fields.exists?(id: permitted[:field_id])
        raise Pundit::NotAuthorizedError
      end
      if permitted[:filter_id].present? && !current_user.organisation.filters.exists?(id: permitted[:filter_id])
        raise Pundit::NotAuthorizedError
      end
    end
end
